// Search and filters follow RMC Standard, so both modes reject the same maps:
// https://github.com/GreepTheSheep/openplanet-MXRandom (GPL-3.0)

namespace Maps {
    const string TMX_URL = "https://trackmania.exchange";

    const int MAX_AUTHOR_TIME_MS = 180000;
    const int MIN_AUTHOR_TIME_MS = 50;
    // TMX tags we leave out: Press Forward, Trial, Kacky, Royal, Arena,
    // FlagRush, Altered Nadeo, Tower and Base Map. The ids are TMX's, none of
    // them documented anywhere, naturally.
    const string EXCLUDED_TAGS = "6,10,23,37,40,46,49,71,72";
    // TMX pack of maps with impossible or cheated author times.
    const int IMPOSSIBLE_MAPPACK_ID = 7695;

    const string MAP_FIELDS = "MapId,MapUid,OnlineMapId,Uploader.UserId,Uploader.Name,MapType,UploadedAt,"
        + "UpdatedAt,Name,GbxMapName,Medals.Author,Medals.Gold,Medals.Silver,Medals.Bronze,AwardCount,"
        + "Tags,OnlineRecordCount,AuthorBeaten,AuthorBeatable";

    const int REGEX_FLAGS = Regex::Flags::ECMAScript | Regex::Flags::CaseInsensitive;

    class MapInfo {
        int tmxId = 0;
        string uid;
        string onlineMapId;
        string name;
        string gbxName;
        string uploader;
        string mapType;
        int authorTime = 0;
        int goldTime = 0;
        int silverTime = 0;
        int bronzeTime = 0;
        int awardCount = 0;
        bool authorBeatable = true;
        array<string> tags;
        int worldRecord = -1;

        void FromTmx(const Json::Value@ json) {
            tmxId = json["MapId"];
            uid = json["MapUid"];
            onlineMapId = Str(json, "OnlineMapId");
            name = CleanName(Str(json, "Name"));
            gbxName = CleanName(Str(json, "GbxMapName"));
            mapType = Str(json, "MapType");
            awardCount = Int(json, "AwardCount", 0);
            authorBeatable = Bool(json, "AuthorBeatable", true);

            if (json.HasKey("Uploader") && json["Uploader"].GetType() == Json::Type::Object) uploader = Str(json["Uploader"], "Name");

            const Json::Value@ medals = json["Medals"];
            authorTime = medals["Author"];
            goldTime = Int(medals, "Gold", 0);
            silverTime = Int(medals, "Silver", 0);
            bronzeTime = Int(medals, "Bronze", 0);

            if (json.HasKey("Tags") && json["Tags"].GetType() == Json::Type::Array) {
                const Json::Value@ tagList = json["Tags"];
                for (uint i = 0; i < tagList.Length; i++) {
                    string tagName = Str(tagList[i], "Name");
                    if (tagName != "") tags.InsertLast(tagName);
                }
            }
        }

        Json::Value@ ToJson() {
            Json::Value@ json = Json::Object();
            json["tmxId"] = tmxId;
            json["uid"] = uid;
            json["onlineMapId"] = onlineMapId;
            json["name"] = name;
            json["uploader"] = uploader;
            json["authorTime"] = authorTime;
            json["goldTime"] = goldTime;
            json["silverTime"] = silverTime;
            json["bronzeTime"] = bronzeTime;
            json["worldRecord"] = worldRecord;
            return json;
        }

        void FromSave(const Json::Value@ json) {
            tmxId = Int(json, "tmxId", 0);
            uid = Str(json, "uid");
            onlineMapId = Str(json, "onlineMapId");
            name = Str(json, "name");
            uploader = Str(json, "uploader");
            authorTime = Int(json, "authorTime", 0);
            goldTime = Int(json, "goldTime", 0);
            silverTime = Int(json, "silverTime", 0);
            bronzeTime = Int(json, "bronzeTime", 0);
            worldRecord = Int(json, "worldRecord", -1);
        }

        bool HasTag(const string &in tagName) {
            return tags.Find(tagName) >= 0;
        }

        int MedalTime(int medal) {
            return Rules::LadderMedalTime(medal, authorTime, GivenMedalTime(medal));
        }

        bool IsMedalEdited(int medal) {
            return Rules::IsMedalEdited(medal, authorTime, GivenMedalTime(medal));
        }

        // what the map file carries, 0 when it has none
        int GivenMedalTime(int medal) {
            if (medal == Rules::MEDAL_GOLD) return goldTime;
            if (medal == Rules::MEDAL_SILVER) return silverTime;
            if (medal == Rules::MEDAL_BRONZE) return bronzeTime;
            return 0;
        }

        int MedalFor(int timeMs) {
            return Rules::MedalForTime(timeMs, authorTime, MedalTime(Rules::MEDAL_GOLD),
                MedalTime(Rules::MEDAL_SILVER), MedalTime(Rules::MEDAL_BRONZE));
        }

        string DownloadUrl() {
            if (onlineMapId != "") return "https://core.trackmania.nadeo.live/maps/" + onlineMapId + "/file";
            return TMX_URL + "/mapgbx/" + tmxId;
        }
    }


    bool Has(const Json::Value@ json, const string &in key) {
        return json !is null && json.GetType() == Json::Type::Object && json.HasKey(key);
    }

    string Str(const Json::Value@ json, const string &in key) {
        if (!Has(json, key)) return "";
        if (json[key].GetType() != Json::Type::String) return "";
        return json[key];
    }

    int Int(const Json::Value@ json, const string &in key, int fallback) {
        if (!Has(json, key)) return fallback;
        if (json[key].GetType() != Json::Type::Number) return fallback;
        return json[key];
    }

    bool Bool(const Json::Value@ json, const string &in key, bool fallback) {
        if (!Has(json, key)) return fallback;
        if (json[key].GetType() != Json::Type::Boolean) return fallback;
        return json[key];
    }

    string CleanName(const string &in raw) {
        return Regex::Replace(raw, "[​-‏﻿\\n]", "").Trim();   // zero-width junk and line breaks, thanks TMX
    }


    bool g_tmxDown = false;
    string g_lastReject;
    dictionary g_impossibleIds;
    bool g_impossibleLoaded = false;

    Json::Value@ GetJson(const string &in url) {
        Net::HttpRequest@ req = Net::HttpRequest();
        req.Method = Net::HttpMethod::Get;
        req.Url = url;
        req.Start();
        while (!req.Finished()) {
            yield();
        }
        if (req.ResponseCode() < 200 || req.ResponseCode() >= 300) {
            trace("tmx answered " + req.ResponseCode() + " for " + url);
            return null;
        }
        try {
            return req.Json();
        } catch {
            return null;
        }
    }

    string SearchUrl() {
        // only maps at least a day old, fresh uploads turn out broken
        string yesterday = Time::FormatStringUTC("%F", Time::Stamp - (24 * 60 * 60));

        array<string> params = {
            "fields=" + Net::UrlEncode(MAP_FIELDS),
            "random=1",
            "count=1",
            "vehicle=" + Net::UrlEncode("1,2,3,4"),     // all four cars, keeps out on-foot
            "maptype=TM_Race",
            "authortimemin=" + MIN_AUTHOR_TIME_MS,
            "authortimemax=" + MAX_AUTHOR_TIME_MS,
            "uploadedbefore=" + yesterday,
            "inhasrecord=1",                            // at least one record holder
            "etag=" + Net::UrlEncode(EXCLUDED_TAGS)
        };

        return TMX_URL + "/api/maps?" + Text::Join(params, "&");
    }

    void LoadImpossibleMaps() {
        if (g_impossibleLoaded) return;

        int lastId = 0;
        bool more = true;
        int found = 0;

        while (more) {
            string url = TMX_URL + "/api/maps?count=1000&fields=MapId&mappackid=" + IMPOSSIBLE_MAPPACK_ID;
            if (lastId != 0) url += "&after=" + lastId;

            Json::Value@ json = GetJson(url);
            if (!Has(json, "Results")) {
                warn("impossible maps list failed");
                return;
            }

            const Json::Value@ items = json["Results"];
            if (items.Length == 0) break;

            for (uint i = 0; i < items.Length; i++) {
                int id = Int(items[i], "MapId", 0);
                if (id == 0) continue;
                g_impossibleIds.Set(tostring(id), true);
                lastId = id;
                found++;
            }

            more = Bool(json, "More", false);
            if (more) sleep(1000);
        }

        g_impossibleLoaded = true;
        trace(found + " impossible maps loaded");
    }

    MapInfo@ FetchOne(dictionary@ played) {
        Json::Value@ json = GetJson(SearchUrl());

        if (!Has(json, "Results")) {
            g_tmxDown = true;
            g_lastReject = "TMX did not answer";
            return null;
        }
        g_tmxDown = false;

        if (json["Results"].GetType() != Json::Type::Array || json["Results"].Length == 0) {
            g_lastReject = "TMX found no map";
            return null;
        }

        MapInfo@ map = MapInfo();
        try {
            map.FromTmx(json["Results"][0]);
        } catch {
            g_lastReject = "the answer from TMX could not be read";
            return null;
        }

        string reason = Reject(map, played);
        if (reason != "") {
            g_lastReject = reason;
            trace("skipped map " + map.name + ": " + reason);
            return null;
        }

        return map;
    }

    // web checks go last, each one costs a request
    string Reject(MapInfo@ map, dictionary@ played) {
        if (map.uid == "" || map.authorTime <= 0) return "TMX gave no map id or author time";

        if (played !is null && played.Exists(map.uid)) return "already played in this run";

        if (map.mapType != "" && !map.mapType.EndsWith("TM_Race")) return "not a race map";

        if (map.authorTime > MAX_AUTHOR_TIME_MS) return "longer than 3 minutes";

        if (!map.authorBeatable) return "TMX staff marked the author time as impossible";

        if (IsImpossible(map)) return "known as impossible, or a template map";

        if (IsLowEffort(map)) return "looks like a low-effort map";

        if (IsUntagged(map)) return "looks like an altered Nadeo, Kacky or Trial map without its tag";

        if (!Nadeo::MapExists(map)) return "not on Nadeo's servers";

        // same as RMC: no records, no map
        map.worldRecord = Nadeo::WorldRecord(map.uid);
        if (map.worldRecord <= 0) return "no world record found";

        return "";
    }

    bool IsImpossible(MapInfo@ map) {
        if (Regex::Contains(map.name, "((24|48|64|128|255) ?x|template|console base)", REGEX_FLAGS)) return true;

        if (Regex::Contains(map.name, "base( map)?\\b", REGEX_FLAGS) && map.authorTime < 15000) return true;

        if (map.authorTime < MIN_AUTHOR_TIME_MS) return true;

        if (map.name.ToLower().Contains("unvalidated")) return true;
        return g_impossibleIds.Exists(tostring(map.tmxId));
    }

    // hacky, but RMC does the same
    bool IsLowEffort(MapInfo@ map) {
        if (map.awardCount > 15) return false;

        array<string> names = { map.name };
        string plainName = Text::StripFormatCodes(map.gbxName);
        if (plainName != "" && plainName != map.name) names.InsertLast(plainName);

        for (uint i = 0; i < names.Length; i++) {
            string name = names[i];

            // made for RMC/RMS/RMT runs, or for free author medals
            if (Regex::Contains(name, "(^|[^a-z])RM[CST]($|[^a-z])|(RM[CST]?|AT) ?free|free ?(RM[CST]?|.*?AT)|RMCF", REGEX_FLAGS)) return true;

            // Snowo was suggested by chybrydra
            // Everios was okay with filtering yeet max-up
            if (Regex::Contains(name, "(snowo map for snowo haters|Everios96 \\[Yeet\\])", REGEX_FLAGS)) return true;

            // streamer bait
            if (map.awardCount < 10 && Regex::Contains(name, "(Scrapie|granady|Ssano|Wirtual)|(\\blars\\b)", REGEX_FLAGS)) return true;

            if (map.awardCount < 5) {
                if (Regex::Contains(name, "Generator|Generated|random.*?gen|gen.*?random|Random map|BPM - Random|\\b(RMM|RMG|R?TGE|RTG)\\b", REGEX_FLAGS)) return true;

                if (Regex::Contains(name, "(^|[^a-z])(awful|pain|ruin(ed|ing?)|worst|lunatic|hell|sorry|killer|cancer|annoying|dumb|stupid|shit(e|ty)?|trash|garbage|impossible|AI|GPT)($|[^a-z])", REGEX_FLAGS)) return true;
            }
        }

        return false;
    }

    bool IsUntagged(MapInfo@ map) {
        if (map.uploader != "Ubisoft Nadeo" && map.uploader != "BigBang1112" && !map.HasTag("Altered Nadeo")) {
            // Seasonal campaign map
            if (
                Regex::Contains(map.name, "(Summer|Fall|Winter|Spring) 202\\d[ -]+\\d{1,2}", REGEX_FLAGS)
                && !Regex::Contains(map.name, "(Community|Project)", REGEX_FLAGS)
            ) {
                return true;
            }
            // Training campaign
            if (Regex::Contains(map.name, "Training (- )?[0-2]?\\d", REGEX_FLAGS) && !map.name.Contains("Better")) return true;

            // TMNF / TM2
            if (
                Regex::Contains(map.name, "\\b[a-e]-?(0[1-9]|1[0-5])(\\b|[- ](Acrobatic|Race|Obstacle|Endurance|Speed))", REGEX_FLAGS)
                && !map.name.ToLower().Contains("a08")
            ) {
                return true;
            }
            // ESWC
            if (
                map.uploader != "MrFunreal" && map.uploader != "Schwabsi"
                && Regex::Contains(map.name, "ESWC.*?[A-I][ -][1-9]", REGEX_FLAGS)
            ) {
                return true;
            }

            // Common Altered Nadeo alterations
            if (Regex::Contains(map.name, "(1[ -]?(UP|DOWN|BACK))|Max[ -]Up|CP1 (is )?End|CPLess|hidden fin|series combined", REGEX_FLAGS)) return true;

            // Alterations usually between parentheses or brackets, like "(Underwater)" or "[Snowcar]", or after a hyphen, like "- Reversed"
            if (Regex::Contains(map.name, "(\\(|\\[|- )(((car)?(Snow|Rally|Desert)( ?car)?)|UW|Underwater|Yeet|Reverse)", REGEX_FLAGS)) return true;
        }
        if (map.awardCount < 5) {
            if (!map.HasTag("Kacky") && Regex::Contains(map.name, "kacky|uber ?bug|\\buber\\b|wtf of what", REGEX_FLAGS)) return true;

            if (!map.HasTag("Trial") && Regex::Contains(map.name, "(^|[^a-z])Trial($|[^a-z])", REGEX_FLAGS)) return true;
        }

        return false;
    }
}
