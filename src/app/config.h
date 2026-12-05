// SPDX-License-Identifier: GPL-3.0-or-later
// Persistent user settings (data folder, window scale, progress).
#pragma once

#include <string>

namespace lem {

struct Config {
    std::string dataDir;
    int scale = 2;
    int lastRating = 0;
    int lastLevel = 0;
    bool music = true;
    bool sfx = true;
};

// Folder for everything the app writes (settings, last replay). Empty (the
// default) means the platform's preferences folder; --documents sets it.
void setDocumentsDir(const std::string& dir);
const std::string& documentsDir();
// Full path of a file in that folder, or "" if no folder is available.
std::string storagePath(const std::string& name);

Config loadConfig();
void saveConfig(const Config& c);

} // namespace lem
