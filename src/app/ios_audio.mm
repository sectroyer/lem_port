// SPDX-License-Identifier: GPL-3.0-or-later
#include "ios_audio.h"

#import <AVFoundation/AVFoundation.h>

namespace lem {

void iosAudioSessionActivate() {
    @autoreleasepool {
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
    }
}

void iosAudioSessionDeactivate() {
    @autoreleasepool {
        AVAudioSession* session = [AVAudioSession sharedInstance];
        // Closing the audio device may already have deactivated the session
        // without telling others; activate it briefly so that the
        // deactivation below carries the notification.
        [session setActive:YES error:nil];
        // Tells the apps we interrupted (music, video) that they may continue.
        NSError* err = nil;
        BOOL ok = [session setActive:NO
                         withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
                               error:&err];
        NSLog(@"Lem_Port: audio session released for other apps: %s%@", ok ? "yes" : "no ",
              err ? err.localizedDescription : @"");
    }
}

} // namespace lem
