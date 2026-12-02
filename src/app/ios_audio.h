// SPDX-License-Identifier: GPL-3.0-or-later
// iOS audio session handling: other apps' audio pauses while the game is in
// front and resumes when the game goes to the background.
#pragma once

namespace lem {

void iosAudioSessionActivate();
void iosAudioSessionDeactivate();

} // namespace lem
