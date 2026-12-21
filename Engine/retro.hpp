#pragma once
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <iomanip>
#include <iostream>
#include <limits>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

#include <set>
struct Change { double time, cents; int expression; };
struct Note { double start, end; int pitch, velocity; double cents=0; std::vector<Change> changes; int expression=127; };
#include <map>
struct Track { std::map<std::string,double> sounds; std::string name; std::vector<Note> notes; };
struct Tempo { double start,bpm,clock; int speed,quality; };
struct ClockEvent { double time; uint32_t micros; };
struct Song {
    std::vector<ClockEvent> autoMap;
    bool fallback=false;
    std::vector<Tempo> tempos;
    void trackerTempo(double at,double rate,double raw,int speed){
        if(!std::isfinite(raw)||!std::isfinite(rate)||rate<=0||speed<=0)return;
        if(!tempos.empty()){
            const auto& prev=tempos.back();
            if(prev.speed==speed&&std::abs(prev.bpm-rate)<0.005&&std::abs(prev.clock-raw)<0.005)return;
        }
        tempos.push_back({at,rate,raw,speed,3});
    }
    std::vector<std::vector<int>> peaks;
    bool xmp=false;
    int model=0;
    std::string name, format;
    double duration=0, bpm=125;
    std::vector<Track> tracks;
    std::vector<std::string> warnings;
    std::string source="Manual";
    int subsongs=1, selectedSong=1;
};
struct Options {
    int model=0, voice=-1;
    bool info=false, useXmp=false;
    std::string samples;
    int instrument=-1;
    std::string database;
    double seconds=0, bpm=0;
    int song=0, transpose=0;
    bool noise=false;
    std::set<int> muted;
    std::string wave, output, trackList, romDir;
};
inline void fail(bool condition, const std::string& msg) { if(condition) throw std::runtime_error(msg); }
inline void closeNote(Track& t, int& active, double time) {
    if(active>=0) { auto& n=t.notes.at(size_t(active)); n.end=std::max(n.start+0.001,time); active=-1; }
}
inline void startNote(Track& t, int& active, double time,int pitch,int velocity,double cents=0) {
    closeNote(t,active,time);
    if(pitch<0 || pitch>127) return;
    if(t.notes.size()>=500000) throw std::runtime_error("Zu viele Noten pro Spur.");
    t.notes.push_back({time,time+0.001,pitch,std::clamp(velocity,1,127),cents}); active=int(t.notes.size()-1);
}
inline std::string safeText(const std::string& s) {
    // Metadata can contain legacy 8-bit text. Preserve ASCII, replace other bytes
    // with '?', avoiding malformed UTF-8 output.
    std::string r;
    for(unsigned char c:s) r+= (c>=32 && c<127)?char(c):'?';
    return r;
}
inline std::string quote(const std::string& s) {
    std::string r="\""; for(char c:safeText(s)) { if(c=='"'||c=='\\') r+='\\'; r+=c; } return r+"\"";
}
inline std::vector<uint8_t> readFile(const std::string& path) {
    std::ifstream f(path,std::ios::binary|std::ios::ate); fail(!f,"Datei kann nicht gelesen werden.");
    auto len=f.tellg(); fail(len<0||len>64*1024*1024,"Datei zu gross (maximal 64 MiB).");
    std::vector<uint8_t> data(static_cast<size_t>(len)); f.seekg(0);
    if(!data.empty()) f.read(reinterpret_cast<char*>(data.data()),len);
    fail(!f,"Datei unvollstaendig gelesen."); return data;
}
Song tracker(const std::vector<uint8_t>& data,const Options& options);
Song sid(const std::vector<uint8_t>& data,const Options& options);
inline void json(const Song& s,std::ostream& out) {
    out<<std::fixed<<std::setprecision(6);
    out<<"{\"tempoFallback\":"<<(s.fallback?"true":"false")<<",\"autoMap\":[";
    for(size_t i=0;i<s.autoMap.size();i++){
        if(i)out<<",";
        out<<"{\"time\":"<<std::setprecision(10)<<s.autoMap[i].time<<",\"micros\":"<<s.autoMap[i].micros<<"}";
    }
    out<<std::setprecision(6)<<"],\"xmp\":"<<(s.xmp?"true":"false")<<",\"model\":"<<s.model<<",\"peaks\":[";
    bool first=true;
    for(const auto& channel:s.peaks){
        if(!first)out<<",";
        first=false;out<<"[";
        for(size_t i=0;i<channel.size();i++){if(i)out<<",";out<<channel[i];}
        out<<"]";
    }
    out<<"],\"tempos\":[";
    for(size_t i=0;i<s.tempos.size();i++){
        const auto& p=s.tempos[i];
        if(i)out<<",";
        out<<"{\"start\":"<<p.start<<",\"bpm\":"<<p.bpm<<",\"clock\":"<<p.clock
           <<",\"speed\":"<<p.speed<<",\"quality\":"<<p.quality<<"}";
    }
    out<<"],\"name\":"<<quote(s.name)<<",\"format\":"<<quote(s.format)<<",\"duration\":"<<s.duration
       <<",\"source\":"<<quote(s.source)<<",\"bpm\":"<<s.bpm<<",\"subsongs\":"<<s.subsongs<<",\"selectedSong\":"<<s.selectedSong<<",\"warnings\":[";
    for(size_t i=0;i<s.warnings.size();++i){if(i)out<<",";out<<quote(s.warnings[i]);}out<<"],\"tracks\":[";
    for(size_t i=0;i<s.tracks.size();++i) {
        if(i)out<<",";
        const auto& t=s.tracks[i]; out<<"{\"name\":"<<quote(t.name)<<",\"sounds\":[";
        bool comma=false;
        for(auto& entry:t.sounds){
            if(comma)out<<",";
            comma=true;
            out<<"{\"label\":"<<quote(entry.first)<<",\"start\":"<<entry.second<<"}";
        }
        out<<"],\"notes\":[";
        for(size_t j=0;j<t.notes.size();++j) {
            if(j)out<<",";
            const auto& n=t.notes[j];out<<"{\"start\":"<<n.start<<",\"end\":"<<n.end<<",\"pitch\":"<<n.pitch<<",\"velocity\":"<<n.velocity<<",\"cents\":"<<n.cents<<"}";
        } out<<"]}";
    } out<<"]}\n";
}
