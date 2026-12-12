class MapResult {
    string name;
    string uploader;
    string uid;
    int tmxId = 0;
    int levelBefore = 0;
    int levelAfter = 0;
    int outcome = Rules::OUTCOME_PLAYING;
    int bestMedal = Rules::MEDAL_NONE;
    int bestTimeMs = -1;
    int timeSpentMs = 0;
    bool crown = false;
    bool spoiled = false;
    bool interrupted = false;

    Json::Value@ ToJson() {
        Json::Value@ json = Json::Object();
        json["name"] = name;
        json["uploader"] = uploader;
        json["uid"] = uid;
        json["tmxId"] = tmxId;
        json["levelBefore"] = levelBefore;
        json["levelAfter"] = levelAfter;
        json["outcome"] = outcome;
        json["bestMedal"] = bestMedal;
        json["bestTimeMs"] = bestTimeMs;
        json["timeSpentMs"] = timeSpentMs;
        json["crown"] = crown;
        json["spoiled"] = spoiled;
        json["interrupted"] = interrupted;
        return json;
    }

    void FromJson(const Json::Value@ json) {
        name = Maps::Str(json, "name");
        uploader = Maps::Str(json, "uploader");
        uid = Maps::Str(json, "uid");
        tmxId = Maps::Int(json, "tmxId", 0);
        levelBefore = Maps::Int(json, "levelBefore", 0);
        levelAfter = Maps::Int(json, "levelAfter", 0);
        outcome = Maps::Int(json, "outcome", Rules::OUTCOME_PLAYING);
        bestMedal = Maps::Int(json, "bestMedal", Rules::MEDAL_NONE);
        bestTimeMs = Maps::Int(json, "bestTimeMs", -1);
        timeSpentMs = Maps::Int(json, "timeSpentMs", 0);
        crown = Maps::Bool(json, "crown", false);
        spoiled = Maps::Bool(json, "spoiled", false);
        interrupted = Maps::Bool(json, "interrupted", false);
    }
}

class Run {
    Rules::Standing standing;
    array<MapResult@> history;
    dictionary played;
    int64 startedAt = 0;
    int64 endedAt = 0;
    Rules::TimeBox box;         // frozen at run start

    // started box on a loaded file = interrupted there
    Maps::MapInfo@ openMap;
    bool openMapStarted = false;
    int openMapTimeMs = 0;

    MapResult@ Book(Maps::MapInfo@ map, int outcome, int bestMedal, int bestTimeMs,
                    int timeSpentMs, bool crown, bool spoiled, bool interrupted) {
        MapResult@ result = MapResult();
        if (map !is null) {
            result.name = map.name;
            result.uploader = map.uploader;
            result.uid = map.uid;
            result.tmxId = map.tmxId;
        }
        result.levelBefore = standing.level;
        result.outcome = outcome;
        result.bestMedal = bestMedal;
        result.bestTimeMs = bestTimeMs;
        result.timeSpentMs = timeSpentMs;
        result.crown = crown;
        result.spoiled = spoiled;
        result.interrupted = interrupted;

        standing.Apply(outcome, crown, timeSpentMs);
        result.levelAfter = standing.level;

        history.InsertLast(result);
        @openMap = null;
        openMapStarted = false;
        return result;
    }

    Json::Value@ ToJson() {
        Json::Value@ json = Json::Object();
        json["startedAt"] = startedAt;
        json["endedAt"] = endedAt;
        json["level"] = standing.level;
        json["peakLevel"] = standing.peakLevel;
        json["cleared"] = standing.cleared;
        json["crowns"] = standing.crowns;
        json["tokens"] = standing.tokens;
        json["totalTimeMs"] = standing.totalTimeMs;
        json["over"] = standing.over;
        // json["version"] = "0.1";
        // json["mapsPlayed"] = history.Length;
        json["timeFactorTenths"] = box.factorTenths;
        json["timeMinMs"] = box.minMs;
        json["timeMaxMs"] = box.maxMs;

        Json::Value@ maps = Json::Array();
        for (uint i = 0; i < history.Length; i++) {
            maps.Add(history[i].ToJson());
        }
        json["history"] = maps;

        if (openMap !is null) {
            json["openMap"] = openMap.ToJson();
            json["openMapStarted"] = openMapStarted;
            json["openMapTimeMs"] = openMapTimeMs;
        }

        return json;
    }

    bool FromJson(const Json::Value@ json) {
        if (!Maps::Has(json, "level") || !Maps::Has(json, "history")) return false;

        startedAt = Maps::Int(json, "startedAt", 0);
        endedAt = Maps::Int(json, "endedAt", 0);
        standing.level = Maps::Int(json, "level", Rules::FIRST_LEVEL);
        standing.peakLevel = Maps::Int(json, "peakLevel", standing.level);
        standing.cleared = Maps::Int(json, "cleared", 0);
        standing.crowns = Maps::Int(json, "crowns", 0);
        standing.tokens = Maps::Int(json, "tokens", 0);
        standing.totalTimeMs = Maps::Int(json, "totalTimeMs", 0);
        standing.over = Maps::Bool(json, "over", false);
        box.factorTenths = Maps::Int(json, "timeFactorTenths", Rules::BOX_FACTOR_TENTHS);
        box.minMs = Maps::Int(json, "timeMinMs", Rules::BOX_MIN_MS);
        box.maxMs = Maps::Int(json, "timeMaxMs", Rules::BOX_MAX_MS);

        if (json["history"].GetType() == Json::Type::Array) {
            const Json::Value@ maps = json["history"];
            for (uint i = 0; i < maps.Length; i++) {
                MapResult@ result = MapResult();
                result.FromJson(maps[i]);
                history.InsertLast(result);
                if (result.uid != "") played.Set(result.uid, true);
            }
        }

        @openMap = null;
        openMapStarted = false;
        if (json.HasKey("openMap") && json["openMap"].GetType() == Json::Type::Object) {
            Maps::MapInfo@ map = Maps::MapInfo();
            map.FromSave(json["openMap"]);
            if (map.uid != "") {
                @openMap = map;
                played.Set(map.uid, true);
                openMapStarted = Maps::Bool(json, "openMapStarted", false);
                openMapTimeMs = Maps::Int(json, "openMapTimeMs", 0);
            }
        }

        return true;
    }
}
