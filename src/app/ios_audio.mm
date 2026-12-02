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
        // Tells the apps we interrupted (music, video) that they may continue.
        [[AVAudioSession sharedInstance]
              setActive:NO
            withOptions:AVAudioSessionSetActiveOptionNotifyOthersOnDeactivation
                  error:nil];
    }
}

} // namespace lem
