#pragma once
#include "retro.hpp"
#include <filesystem>
// Signed PCM, little endian on Intel and Apple Silicon.
class Wave {
    std::ofstream file;
    uint32_t bytes=0;
    int width, block, offset=0;
    std::vector<std::vector<int>> levels;

    void put(uint32_t value,int n) {
        while(n--){file.put(char(value&255)); value>>=8;}
    }
public:
    Wave(const Options& o,int channels,int voices,int rate=48000):width(channels),block(rate/30) {
        if((!o.wave.empty()||o.voice>=0)&&rate>=30000)levels.resize(channels);
        if(o.wave.empty()) return;
        for(int i:o.muted)fail(i<0||i>=voices,"Ungueltige Monitor-Spur.");
        fail(std::filesystem::exists(std::filesystem::symlink_status(o.wave)),"Vorschau-Ziel existiert bereits.");
        file.open(o.wave,std::ios::binary);
        fail(!file,"Vorschau kann nicht erstellt werden.");
        file<<"RIFF";put(0,4);file<<"WAVEfmt ";put(16,4);put(1,2);
        put(channels,2);put(rate,4);put(2*rate*channels,4);
        put(channels*2,2);put(16,2);file<<"data";put(0,4);
    }
    void append(const int16_t* data,size_t samples){
        if(!levels.empty()){
            for(size_t i=0;i<samples;i+=width){
                for(int c=0;c<width;++c){
                    auto& row=levels[c];
                    if(!offset)row.push_back(0);
                    row.back()=std::max(row.back(),std::abs(int(data[i+c])));
                }
                if(++offset==block)offset=0;
            }
        }
        if(!file.is_open())return;
        file.write(reinterpret_cast<const char*>(data),samples*2);
        bytes+=uint32_t(samples*2);
    }
    void discard(const std::string& path){
        if(!file.is_open())return;
        file.close();
        std::filesystem::remove(path);
    }
    void finish(Song& song,double monoDuration=0){
        song.peaks=std::move(levels);
        if(!file.is_open())return;
        if(monoDuration>0){
            uint32_t rate=std::lround(bytes/(2*width*monoDuration));
            file.seekp(24);put(rate,4);put(rate*2*width,4);
        }
        file.seekp(4);put(bytes+36,4);file.seekp(40);put(bytes,4);
        file.close();fail(!file||!bytes,"Fehler beim Schreiben der Audiovorschau.");
    }
};
