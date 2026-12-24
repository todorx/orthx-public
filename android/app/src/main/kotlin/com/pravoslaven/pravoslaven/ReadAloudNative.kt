package com.pravoslaven.pravoslaven

/**
 * The RHVoice engine and the Suze voice, in libreadaloud.so (src/main/cpp).
 * Used only by [ReadAloudChannel], and from one thread at a time, except
 * [cancel].
 */
object ReadAloudNative {
    init {
        System.loadLibrary("readaloud")
    }

    /** Starts the engine on a folder with `languages` and `voices`. */
    external fun init(dataDir: String): Boolean

    /**
     * [utf8Text] as 16-bit mono samples, or null when it failed or was
     * cancelled (see [lastError]). The sample rate goes to rateOut[0].
     */
    external fun synthesize(utf8Text: ByteArray, rate: Double, rateOut: IntArray): ShortArray?

    /** Cuts the synthesis in progress short. Callable from any thread. */
    external fun cancel()

    external fun lastError(): String
}
