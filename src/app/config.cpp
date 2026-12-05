// SPDX-License-Identifier: GPL-3.0-or-later
#include "config.h"

#include <SDL3/SDL.h>

#include <fstream>

namespace lem {

namespace {

std::string& documentsFolder() {
    static std::string dir;
    return dir;
}

std::string configPath() {
    std::string p = storagePath("config.txt");
    return p.empty() ? "lem_port.cfg" : p;
}

} // namespace

void setDocumentsDir(const std::string& dir) {
    documentsFolder() = dir;
}

const std::string& documentsDir() {
    return documentsFolder();
}

std::string storagePath(const std::string& name) {
    const std::string& docs = documentsFolder();
    if (!docs.empty()) return docs + (docs.back() == '/' ? "" : "/") + name;
    // Note: SDL_GetPrefPath creates the folder, so it is only asked here.
    char* base = SDL_GetPrefPath("lem_port", "lem_port");
    if (!base) return {};
    std::string p = std::string(base) + name;
    SDL_free(base);
    return p;
}

Config loadConfig() {
    Config c;
    std::ifstream f(configPath());
    std::string line;
    while (std::getline(f, line)) {
        auto eq = line.find('=');
        if (eq == std::string::npos) continue;
        std::string k = line.substr(0, eq), v = line.substr(eq + 1);
        try {
            if (k == "data") c.dataDir = v;
            else if (k == "scale") c.scale = std::max(1, std::stoi(v));
            else if (k == "rating") c.lastRating = std::stoi(v);
            else if (k == "level") c.lastLevel = std::stoi(v);
            else if (k == "music") c.music = v == "1";
            else if (k == "sfx") c.sfx = v == "1";
        } catch (...) {
        }
    }
    return c;
}

void saveConfig(const Config& c) {
    std::ofstream f(configPath());
    f << "data=" << c.dataDir << "\n"
      << "scale=" << c.scale << "\n"
      << "rating=" << c.lastRating << "\n"
      << "level=" << c.lastLevel << "\n"
      << "music=" << (c.music ? 1 : 0) << "\n"
      << "sfx=" << (c.sfx ? 1 : 0) << "\n";
}

} // namespace lem
