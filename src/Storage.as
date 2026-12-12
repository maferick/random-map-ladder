namespace Storage {
    Run@ g_best;
    bool g_bestLoaded = false;

    string RunPath() {
        return IO::FromStorageFolder("run-in-progress.json");
    }

    string BestPath() {
        return IO::FromStorageFolder("personal-best.json");
    }

    Json::Value@ ReadFile(const string &in path) {
        if (!IO::FileExists(path)) return null;
        try {
            return Json::FromFile(path);
        } catch {
            warn("could not read " + path + ": " + getExceptionInfo());
            return null;
        }
    }

    void SaveRun(Run@ run) {
        try {
            Json::ToFile(RunPath(), run.ToJson());
        } catch {
            warn("save failed: " + getExceptionInfo());
        }
    }

    Run@ LoadRun() {
        Json::Value@ json = ReadFile(RunPath());
        Run@ run = Run();
        if (!run.FromJson(json)) return null;
        return run;
    }

    void DeleteRun() {
        if (IO::FileExists(RunPath())) IO::Delete(RunPath());
    }

    Run@ PersonalBest() {
        if (!g_bestLoaded) {
            g_bestLoaded = true;
            Run@ run = Run();
            if (run.FromJson(ReadFile(BestPath()))) @g_best = run;
        }
        return g_best;
    }

    void SavePersonalBest(Run@ run) {
        @g_best = run;
        g_bestLoaded = true;
        try {
            Json::ToFile(BestPath(), run.ToJson());
        } catch {
            warn("best save failed: " + getExceptionInfo());
        }
    }
}
