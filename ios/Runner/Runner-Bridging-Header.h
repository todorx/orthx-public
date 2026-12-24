#import "GeneratedPluginRegistrant.h"

@import RHVoiceObjC;

// RHSpeechSynthesizer's synchronous synthesis to a file, defined in its
// RHSpeechSynthesizer.mm (RHVoice-spm 1.18.3, ios/ThirdParty/RHVoice-spm) but
// left out of its public header. ReadAloudChannel.swift checks that it is
// there before using it.
@interface RHSpeechSynthesizer (ReadAloudSynchronous)
- (void)synthesizeInternalUtterance:(RHSpeechUtterance *)utterance
                       toFileAtPath:(NSString *)path
    NS_SWIFT_NAME(synthesizeInternal(utterance:toFileAtPath:));
@end
