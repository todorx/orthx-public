package com.pravoslaven.pravoslaven

import android.app.Activity
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ApplicationInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.util.concurrent.Executors

/**
 * Reads Macedonian aloud for lib/services/read_aloud.dart, with the RHVoice
 * engine and the Suze voice built into the app (src/main/cpp, and the
 * RHVoiceData folder in the app's assets). Nothing is downloaded. The Android
 * twin of ios/Runner/ReadAloudChannel.swift, with the same calls and events.
 *
 * Dart sends a list of utterances (verses, sentences of a prayer) and the one
 * to start at. Each is synthesized on a background thread while the one
 * before it plays, so the reading runs on without gaps, and played through an
 * AudioTrack. Progress goes back as `event` calls carrying the session
 * number Dart gave, so news of a reading Dart has already left behind is
 * recognised and ignored.
 *
 * Reading pauses when another app or a call takes the audio, when the
 * headphones are unplugged and when the app leaves the screen; Dart is told,
 * and the reader resumes it. The screen is kept awake while reading, so a
 * long житие is not cut off by the screen timeout.
 *
 * All state is touched on the main thread only; the one worker thread owns
 * the engine.
 */
class ReadAloudChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    /** One utterance as audio; no samples means there was nothing to say. */
    private class Clip(val samples: ShortArray, val sampleRate: Int)

    private val channel = MethodChannel(messenger, "pravoslaven/read_aloud")
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor { Thread(it, "read-aloud-synth") }
    private val audioManager = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
        .build()

    // The voice: null until loaded, then whether it could be.
    private var voice: Boolean? = null
    private val voiceWaiters = ArrayList<(Boolean) -> Unit>()

    // Reading state.
    private var items: List<String> = emptyList()
    private var session = 0
    private var rate = 1.0
    private var current = 0
    private var active = false
    private var paused = false
    private var resumeAfterFocus = false

    /** Bumped whenever what is synthesized or played stops being wanted; read by the worker too. */
    @Volatile
    private var generation = 0
    private val clips = HashMap<Int, Clip>()

    /** Items being synthesized, by the request that will deliver them. */
    private val pending = HashMap<Int, Int>()
    private var nextRequest = 0

    // The utterance being heard.
    private var track: AudioTrack? = null
    private var playing: Int? = null
    private var playingFrames = 0
    private var lastHead = 0
    private var lastProgressAt = 0L

    private var focusRequest: AudioFocusRequest? = null
    private var noisyRegistered = false

    init {
        channel.setMethodCallHandler { call, result -> handle(call, result) }
    }

    // region Calls from Dart

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> loadVoice { result.success(it) }
            "speak" -> {
                val texts = call.argument<List<*>>("items")?.map { it?.toString() ?: "" }
                if (texts.isNullOrEmpty()) {
                    result.error("bad_args", "speak needs items", null)
                    return
                }
                speak(
                    texts,
                    start = call.argument<Number>("startIndex")?.toInt() ?: 0,
                    rate = call.argument<Number>("rate")?.toDouble() ?: 1.0,
                    session = call.argument<Number>("session")?.toInt() ?: 0,
                    result = result,
                )
            }
            "pause" -> {
                pause(notify = false)
                result.success(null)
            }
            "resume" -> {
                resume(notify = false)
                result.success(null)
            }
            "stop" -> {
                stop()
                result.success(null)
            }
            "setRate" -> {
                setRate(call.argument<Number>("rate")?.toDouble() ?: 1.0)
                result.success(null)
            }
            "synthesizeToFile" -> synthesizeToFile(call, result)
            else -> result.notImplemented()
        }
    }

    private fun speak(texts: List<String>, start: Int, rate: Double, session: Int, result: MethodChannel.Result) {
        loadVoice { loaded ->
            if (!loaded) {
                result.error("unavailable", "The Macedonian voice did not load.", null)
                return@loadVoice
            }
            halt()
            if (!requestFocus()) {
                result.error("audio_focus", "The audio is in use by a call or another app.", null)
                return@loadVoice
            }
            items = texts
            this.session = session
            this.rate = rate
            current = start.coerceIn(0, texts.size - 1)
            active = true
            paused = false
            setKeepAwake(true)
            registerNoisy()
            prepare(current)
            result.success(null)
        }
    }

    private fun pause(notify: Boolean) {
        if (!active || paused) return
        paused = true
        track?.pause()
        main.removeCallbacks(poll)
        setKeepAwake(false)
        if (notify) send("paused")
    }

    private fun resume(notify: Boolean) {
        if (!active || !paused) return
        if (!requestFocus()) {
            send("error", message = "The audio is in use by a call or another app.")
            return
        }
        paused = false
        setKeepAwake(true)
        val t = track
        if (t != null) {
            t.play()
            startPolling()
        } else {
            prepare(current)
        }
        if (notify) send("resumed")
    }

    private fun stop() {
        if (!active) return
        halt()
        abandonFocus()
    }

    /** A new speed applies from the next item: the one playing carries on, and whatever was synthesized ahead at the old speed is thrown away. */
    private fun setRate(value: Double) {
        rate = value
        if (!active) return
        ReadAloudNative.cancel()
        pending.clear()
        clips.keys.retainAll { it == playing }
        prefetch(playing ?: (current - 1))
        if (playing == null) prepare(current)
    }

    // endregion

    // region The voice

    /** Puts the voice data in place and starts the engine, once; [done] runs on the main thread. */
    private fun loadVoice(done: (Boolean) -> Unit) {
        voice?.let {
            done(it)
            return
        }
        voiceWaiters += done
        if (voiceWaiters.size > 1) return
        worker.execute {
            val loaded = try {
                ReadAloudNative.init(installData().path).also {
                    if (!it) Log.e(TAG, "The voice did not start: ${ReadAloudNative.lastError()}")
                }
            } catch (e: Throwable) {
                Log.e(TAG, "The voice did not load", e)
                false
            }
            main.post {
                voice = loaded
                val waiting = ArrayList(voiceWaiters)
                voiceWaiters.clear()
                waiting.forEach { it(loaded) }
            }
        }
    }

    /**
     * The engine reads files from a folder, not from the APK, so the voice
     * data (assets/RHVoiceData, from ios/Runner/RHVoiceData) is copied to the
     * app's files folder, again after every update of the app.
     */
    private fun installData(): File {
        val root = File(activity.filesDir, "RHVoiceData")
        val marker = File(activity.filesDir, "RHVoiceData.stamp")
        val stamp = activity.packageManager.getPackageInfo(activity.packageName, 0).lastUpdateTime.toString()
        if (root.isDirectory && marker.isFile && marker.readText() == stamp) return root
        marker.delete()
        val fresh = File(activity.filesDir, "RHVoiceData.new")
        fresh.deleteRecursively()
        copyAsset("RHVoiceData", fresh)
        root.deleteRecursively()
        check(fresh.renameTo(root)) { "Could not put the voice data in place." }
        marker.writeText(stamp)
        return root
    }

    private fun copyAsset(path: String, to: File) {
        val children = activity.assets.list(path)
        if (children.isNullOrEmpty()) {
            to.parentFile?.mkdirs()
            activity.assets.open(path).use { input -> to.outputStream().use { input.copyTo(it) } }
        } else {
            to.mkdirs()
            for (child in children) copyAsset("$path/$child", File(to, child))
        }
    }

    /** Runs on the worker. Null when it failed or was cancelled. */
    private fun synthesize(text: String, speed: Double): Clip? {
        if (text.isBlank()) return SILENT
        return try {
            val rateOut = IntArray(1)
            val samples = ReadAloudNative.synthesize(text.toByteArray(Charsets.UTF_8), speed, rateOut)
            when {
                samples == null -> {
                    Log.w(TAG, "Synthesis: ${ReadAloudNative.lastError()}")
                    null
                }
                samples.isEmpty() || rateOut[0] <= 0 -> SILENT
                else -> Clip(samples, rateOut[0])
            }
        } catch (e: Throwable) {
            Log.e(TAG, "Synthesis threw", e)
            null
        }
    }

    // endregion

    // region Making items ready

    /** Makes sure item [index] is synthesized or on its way, and plays it as soon as it is ready if it is the current one. */
    private fun prepare(index: Int) {
        if (!active || index < 0 || index >= items.size) return
        if (clips.containsKey(index)) {
            if (index == current && playing == null) play(index)
            return
        }
        if (pending.containsKey(index)) return
        val request = ++nextRequest
        val gen = generation
        val text = items[index]
        val speed = rate
        pending[index] = request
        worker.execute {
            if (gen != generation) return@execute
            val clip = synthesize(text, speed)
            main.post {
                if (gen != generation || !active || pending[index] != request) return@post
                pending.remove(index)
                // Nothing to say (punctuation only) or it failed: go on to the next.
                clips[index] = clip ?: SILENT
                if (index == current && playing == null) play(index)
            }
        }
    }

    private fun prefetch(after: Int) {
        for (next in after + 1..after + LOOK_AHEAD) if (next < items.size) prepare(next)
    }

    // endregion

    // region Playback

    private fun play(index: Int) {
        val clip = clips[index] ?: return
        if (clip.samples.isEmpty()) {
            played(index, generation)
            return
        }
        var made: AudioTrack? = null
        try {
            val format = AudioFormat.Builder()
                .setSampleRate(clip.sampleRate)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                .build()
            made = AudioTrack.Builder()
                .setAudioAttributes(attributes)
                .setAudioFormat(format)
                .setBufferSizeInBytes(clip.samples.size * 2)
                .setTransferMode(AudioTrack.MODE_STATIC)
                .build()
            check(made.write(clip.samples, 0, clip.samples.size) == clip.samples.size) { "Short write." }
        } catch (e: Exception) {
            Log.e(TAG, "Could not play item $index", e)
            made?.release()
            fail(e.message ?: "Could not play.")
            return
        }
        val built: AudioTrack = checkNotNull(made)
        track = built
        playing = index
        playingFrames = clip.samples.size
        if (!paused) {
            built.play()
            startPolling()
        }
        send("itemStarted", index = index)
        prefetch(index)
    }

    /** Watches the playback head; a track gives no callback at its end that every phone keeps to. */
    private val poll = object : Runnable {
        override fun run() {
            val t = track
            val index = playing
            if (!active || paused || t == null || index == null) return
            val head = t.playbackHeadPosition
            val now = SystemClock.uptimeMillis()
            when {
                head >= playingFrames -> played(index, generation)
                head != lastHead -> {
                    lastHead = head
                    lastProgressAt = now
                    main.postDelayed(this, POLL_MS)
                }
                now - lastProgressAt > STALL_MS -> fail("The playback stalled.")
                else -> main.postDelayed(this, POLL_MS)
            }
        }
    }

    private fun startPolling() {
        lastHead = -1
        lastProgressAt = SystemClock.uptimeMillis()
        main.removeCallbacks(poll)
        main.post(poll)
    }

    /** Item [index] has been heard to its end (or had nothing in it). */
    private fun played(index: Int, gen: Int) {
        if (!active || gen != generation || index != current) return
        main.removeCallbacks(poll)
        releaseTrack()
        playing = null
        clips.remove(index)
        val next = index + 1
        if (next >= items.size) {
            val finished = session
            halt()
            abandonFocus()
            send("finished", session = finished)
            return
        }
        current = next
        if (!paused) prepare(next)
    }

    private fun fail(message: String) {
        send("error", message = message)
        halt()
        abandonFocus()
    }

    /** Stops playback and forgets the reading; the audio focus stays, for a reading that follows at once. */
    private fun halt() {
        generation++
        if (voice == true) ReadAloudNative.cancel()
        main.removeCallbacks(poll)
        releaseTrack()
        items = emptyList()
        clips.clear()
        pending.clear()
        playing = null
        active = false
        paused = false
        resumeAfterFocus = false
        setKeepAwake(false)
        unregisterNoisy()
    }

    private fun releaseTrack() {
        track?.let {
            try {
                it.stop()
            } catch (_: IllegalStateException) {
            }
            it.release()
        }
        track = null
    }

    private fun setKeepAwake(on: Boolean) {
        activity.window.apply {
            if (on) addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            else clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    private fun send(type: String, index: Int? = null, message: String? = null, session: Int? = null) {
        val event = hashMapOf<String, Any>("type" to type, "session" to (session ?: this.session))
        if (index != null) event["index"] = index
        if (message != null) event["message"] = message
        channel.invokeMethod("event", event)
    }

    // endregion

    // region The rest of the phone

    private fun requestFocus(): Boolean {
        val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val request = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(attributes)
                .setWillPauseWhenDucked(true)
                .setOnAudioFocusChangeListener(::onFocusChange, main)
                .build()
                .also { focusRequest = it }
            audioManager.requestAudioFocus(request)
        } else {
            @Suppress("DEPRECATION")
            audioManager.requestAudioFocus(::onFocusChange, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN)
        }
        return granted == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
    }

    /** Gives the audio back, so music that was playing before can carry on. */
    private fun abandonFocus() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            focusRequest?.let { audioManager.abandonAudioFocusRequest(it) }
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(::onFocusChange)
        }
    }

    private fun onFocusChange(change: Int) {
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                // Another app took the audio for good: stay paused.
                if (!active) return
                resumeAfterFocus = false
                pause(notify = true)
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                // A call or a navigation voice: carry on when it is done.
                if (!active) return
                resumeAfterFocus = !paused
                pause(notify = true)
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (active && resumeAfterFocus) {
                    resumeAfterFocus = false
                    resume(notify = true)
                }
            }
        }
    }

    /** Headphones unplugged: do not carry on out loud. */
    private val noisy = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (intent.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) pause(notify = true)
        }
    }

    private fun registerNoisy() {
        if (noisyRegistered) return
        val filter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            activity.registerReceiver(noisy, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            activity.registerReceiver(noisy, filter)
        }
        noisyRegistered = true
    }

    private fun unregisterNoisy() {
        if (!noisyRegistered) return
        noisyRegistered = false
        try {
            activity.unregisterReceiver(noisy)
        } catch (_: IllegalArgumentException) {
        }
    }

    /** The app left the screen (another app, the home screen, the screen turning off). */
    fun onBackground() = pause(notify = true)

    fun release() {
        halt()
        abandonFocus()
        channel.setMethodCallHandler(null)
        worker.shutdown()
    }

    // endregion

    // region Debug

    /**
     * Writes [text] as a WAV at `path`, relative to the app's cache folder
     * unless absolute, and answers with the absolute path. For checking the
     * voice; not in release builds.
     */
    private fun synthesizeToFile(call: MethodCall, result: MethodChannel.Result) {
        if (activity.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE == 0) {
            result.notImplemented()
            return
        }
        val text = call.argument<String>("text") ?: ""
        val path = call.argument<String>("path") ?: "read_aloud.wav"
        val speed = rate
        loadVoice { loaded ->
            if (!loaded) {
                result.error("unavailable", "The voice did not load.", null)
                return@loadVoice
            }
            worker.execute {
                val file = if (path.startsWith("/")) File(path) else File(activity.cacheDir, path)
                val clip = synthesize(text, speed)
                main.post {
                    if (clip == null || clip.samples.isEmpty()) {
                        result.error("failed", "Nothing was synthesized.", null)
                    } else {
                        try {
                            writeWav(file, clip)
                            result.success(file.path)
                        } catch (e: Exception) {
                            result.error("failed", e.message, null)
                        }
                    }
                }
            }
        }
    }

    private fun writeWav(file: File, clip: Clip) {
        val bytes = clip.samples.size * 2
        file.delete()
        RandomAccessFile(file, "rw").use { out ->
            fun int(v: Int) = byteArrayOf(v.toByte(), (v shr 8).toByte(), (v shr 16).toByte(), (v shr 24).toByte())
            fun short(v: Int) = byteArrayOf(v.toByte(), (v shr 8).toByte())
            out.write("RIFF".toByteArray()); out.write(int(36 + bytes))
            out.write("WAVEfmt ".toByteArray()); out.write(int(16)); out.write(short(1)); out.write(short(1))
            out.write(int(clip.sampleRate)); out.write(int(clip.sampleRate * 2)); out.write(short(2)); out.write(short(16))
            out.write("data".toByteArray()); out.write(int(bytes))
            val buffer = ByteArray(bytes)
            for ((i, s) in clip.samples.withIndex()) {
                buffer[2 * i] = s.toInt().toByte()
                buffer[2 * i + 1] = (s.toInt() shr 8).toByte()
            }
            out.write(buffer)
        }
    }

    // endregion

    private companion object {
        const val TAG = "ReadAloud"

        /** How many items past the playing one are synthesized ahead. */
        const val LOOK_AHEAD = 2
        const val POLL_MS = 40L
        const val STALL_MS = 4000L
        val SILENT = Clip(ShortArray(0), 0)
    }
}
