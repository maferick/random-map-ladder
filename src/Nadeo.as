namespace Nadeo {
    const string AUDIENCE = "NadeoLiveServices";
    bool g_ready = false;

    void SignIn() {
        NadeoServices::AddAudience(AUDIENCE);
        while (!NadeoServices::IsAuthenticated(AUDIENCE)) {
            yield(); // SignIn is a coroutine until the token is in
        }
        g_ready = true;
    }

    bool IsReady() {
        return g_ready;
    }

    Json::Value@ GetJson(const string &in url) {
        if (!g_ready) return null;

        try {
            Net::HttpRequest@ req = NadeoServices::Get(AUDIENCE, url);
            req.Start();
            while (!req.Finished()) {
                yield();
            }
            return req.Json();
        } catch {
            warn("nadeo request failed: " + getExceptionInfo());
            return null;
        }
    }

    // fetch and hand back an object, or null for anything that isn't one
    Json::Value@ GetObject(const string &in url) {
        Json::Value@ json = GetJson(url);
        if (json is null || json.GetType() != Json::Type::Object) return null;
        return json;
    }

    bool MapExists(Maps::MapInfo@ map) {
        // TMX already has the id, no need to ask.
        if (map.onlineMapId != "") return true;
        Json::Value@ json = GetObject(NadeoServices::BaseURLLive() + "/api/token/map/" + map.uid);
        if (json is null) return false;
        return Maps::Str(json, "uid") == map.uid;
    }

    int WorldRecord(const string &in mapUid) {
        string url = NadeoServices::BaseURLLive() + "/api/token/leaderboard/group/Personal_Best/map/"
            + mapUid + "/top?length=1&onlyWorld=true&offset=0";

        Json::Value@ json = GetObject(url);
        if (json is null) return -1;

        try {
            int best = json["tops"][0]["top"][0]["score"];
            return best > 0 ? best : -1;
        } catch {
            return -1;
        }
    }
}
