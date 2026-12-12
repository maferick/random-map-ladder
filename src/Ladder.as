// Random Map Ladder -- a game mode for Trackmania (2020) on Openplanet.

namespace Ladder {
    enum Phase {
        Idle,
        Playing,
        Finished
    }

    enum Hold {
        Running,
        FindingMap,
        WrongMap,
        LoadingScreen,
        PauseMenu,
        Spoiled,        // someone else's ghost was watched on it
        WaitingForStart
    }

    Phase g_phase = Phase::Idle;
    Hold g_hold = Hold::FindingMap;

    Run@ g_run;
    Run@ g_unfinished;
    bool g_newBest = false;
    int g_serial = 0;           // stale coroutines compare this and bail

    Maps::MapInfo@ g_map;
    Maps::MapInfo@ g_next;
    bool g_switching = false;
    bool g_preloading = false;
    int g_searchTries = 0;

    int g_boxTotalMs = 0;
    int g_boxLeftMs = 0;
    int g_timeOnMapMs = 0;
    int g_bestTimeMs = -1;
    int g_bestMedal = Rules::MEDAL_NONE;
    bool g_boxStarted = false;
    bool g_spoiled = false;
    bool g_crown = false;
    bool g_holdTold = false;
    bool g_finishRead = false;

    bool IsPlaying() {
        return g_phase == Phase::Playing && g_run !is null;
    }

    int Level() {
        return g_run is null ? 0 : g_run.standing.level;
    }

    bool Stale(int serial) {
        return serial != g_serial || !IsPlaying();
    }

    bool CanProcessMap() {
        return IsPlaying() && g_map !is null && !g_switching;
    }

    void ClearMaps() {
        @g_map = null;
        @g_next = null;
    }

    void ResetMapState() {
        g_timeOnMapMs = 0;
        g_bestTimeMs = -1;
        g_bestMedal = Rules::MEDAL_NONE;
        g_boxStarted = false;
        g_spoiled = false;
        g_crown = false;
        g_holdTold = false;
        g_finishRead = false;
    }

    void LoadSavedRun() {
        Run@ saved = Storage::LoadRun();
        if (saved is null) return;

        // a map interrupted mid-box counts as a fall
        if (saved.openMap !is null && saved.openMapStarted) {
            saved.Book(saved.openMap, Rules::OUTCOME_FALL, Rules::MEDAL_NONE, -1, saved.openMapTimeMs, false, false, true);
        } else {
            @saved.openMap = null;
            saved.openMapStarted = false;
        }

        if (saved.standing.over) {
            @g_run = saved;
            EndRun();
            return;
        }

        Storage::SaveRun(saved);
        @g_unfinished = saved;
    }

    string WhyNotStart() {
        if (!Game::CanPlayMaps()) return Game::ERR_NO_ACCESS;
        if (!Nadeo::IsReady()) return "Still signing in to Nadeo's services.";
        if (Game::IsEditorOpen()) return Game::ERR_EDITOR_OPEN;
        if (Game::IsLoadingMap()) return "A map is loading.";
        return "";
    }

    void StartNew() {
        if (WhyNotStart() != "" || IsPlaying()) return;

        Storage::DeleteRun();
        @g_unfinished = null;

        Run@ run = Run();
        run.startedAt = Time::Stamp;
        run.box = Settings::TimeBox();   // box is fixed at run start
        Begin(run);
    }

    void Continue() {
        if (WhyNotStart() != "" || IsPlaying() || g_unfinished is null) return;

        Run@ run = g_unfinished;
        @g_unfinished = null;
        Begin(run);
    }

    void Begin(Run@ run) {
        g_serial++;
        @g_run = run;
        ClearMaps();
        g_newBest = false;
        g_switching = false;
        g_phase = Phase::Playing;
        g_hold = Hold::FindingMap;

        Storage::SaveRun(g_run);
        startnew(RunLoop);
        startnew(SwitchMap);
    }

    void EndUnfinished() {
        if (g_unfinished is null || IsPlaying()) return;
        @g_run = g_unfinished;
        @g_unfinished = null;
        g_run.standing.over = true;
        EndRun();
    }

    void SaveAndQuit() {
        if (!IsPlaying()) return;

        if (g_map !is null && g_boxStarted) {
            LogMap(Rules::OUTCOME_FALL, true);
            if (g_run.standing.over) {
                EndRun();
                return;
            }
        }

        g_serial++;
        @g_run.openMap = null;
        g_run.openMapStarted = false;
        Storage::SaveRun(g_run);

        @g_unfinished = g_run;
        @g_run = null;
        ClearMaps();
        g_phase = Phase::Idle;
        Notify::Info("Run saved", "You can continue it from the Random Map Ladder window.");
    }

    void EndRunNow() {
        if (!IsPlaying()) return;

        if (g_map !is null) {
            LogMap(Rules::OUTCOME_RUN_ENDED, false);
        } else {
            g_run.standing.over = true;
        }
        EndRun();
    }

    void EndRun() {
        g_serial++;
        g_run.standing.over = true;
        g_run.endedAt = Time::Stamp;
        @g_run.openMap = null;
        ClearMaps();

        g_newBest = SubmitRun(g_run);
        Storage::DeleteRun();
        g_phase = Phase::Finished;

        string summary = "Highest level: " + g_run.standing.peakLevel + ". Maps cleared: " + g_run.standing.cleared + ".";
        if (g_newBest) {
            Notify::Good("Run over. New personal best!", summary);
        } else {
            Notify::Info("Run over", summary);
        }
    }

    // TODO: online leaderboard. Until then a run only competes with the local best.
    bool SubmitRun(Run@ run) {
        Run@ best = Storage::PersonalBest();
        bool better = best is null || Rules::CompareScore(run.standing, best.standing) > 0;
        if (better) Storage::SavePersonalBest(run);
        return better;
    }

    void BackToStart() {
        if (g_phase != Phase::Finished) return;
        @g_run = null;
        g_phase = Phase::Idle;
    }


    void Preload() {
        if (g_preloading) return;
        g_preloading = true;
        g_searchTries = 0;
        int serial = g_serial;

        Maps::LoadImpossibleMaps();

        while (!Stale(serial) && g_next is null) {
            Maps::MapInfo@ map = Maps::FetchOne(g_run.played);
            if (Stale(serial)) break;

            if (map !is null) {
                @g_next = map;
                break;
            }

            g_searchTries++;
            // 15 in a row means TMX is down, stop hammering it
            sleep(g_searchTries >= 15 ? 5000 : 2000);
        }

        g_preloading = false;
    }

    // both switch paths end the same way: hand the url to the game, and only
    // clear the switching flag if this coroutine is still the current one
    void LoadMap(Maps::MapInfo@ map, int serial) {
        Game::LoadMap(map.DownloadUrl());
        if (!Stale(serial)) g_switching = false;
    }

    void SwitchMap() {
        if (g_switching) return;
        g_switching = true;
        int serial = g_serial;

        while (g_next is null) {
            if (Stale(serial)) {
                g_switching = false;
                return;
            }
            if (!g_preloading) {
                startnew(Preload);
            }
            yield();
        }

        if (Stale(serial)) {
            g_switching = false;
            return;
        }

        Maps::MapInfo@ map = g_next;
        @g_next = null;
        OpenMap(map);
        startnew(Preload);

        Notify::Info("Level " + Level() + ": " + map.name, "By " + map.uploader + ". Needs " + Words::Medal(Rules::NeededMedal(Level())) + ".");
        LoadMap(map, serial);
    }

    void OpenMap(Maps::MapInfo@ map) {
        @g_map = map;
        ResetMapState();
        g_boxTotalMs = Rules::BoxTimeMs(Level(), map.authorTime, g_run.box);
        g_boxLeftMs = g_boxTotalMs;

        g_run.played.Set(map.uid, true);
        @g_run.openMap = map;
        g_run.openMapStarted = false;
        g_run.openMapTimeMs = 0;
        Storage::SaveRun(g_run);
    }

    void ReturnToMap() {
        if (!CanProcessMap()) return;
        g_switching = true;
        LoadMap(g_map, g_serial);
    }


    Hold WhyHeld() {
        if (g_switching || g_map is null || Game::IsLoadingMap()) {
            return Hold::FindingMap;
        }

        if (!Game::IsMapCorrect(g_map.uid)) {
            return Hold::WrongMap;
        }

        if (Game::IsLoadingScreen()) {
            return Hold::LoadingScreen;
        }

        if (Game::IsPauseMenuOpen()) {
            return Hold::PauseMenu;
        }

        if (g_spoiled) {
            return Hold::Spoiled;
        }

        if (!g_boxStarted && !Game::IsPlayerReady()) {
            return Hold::WaitingForStart;
        }
        return Hold::Running;
    }

    void RunLoop() {
        int serial = g_serial;
        uint last = Time::Now;
        uint lastGhostCheck = 0;
        uint lastSave = 0;

        while (!Stale(serial)) {
            yield();
            if (Stale(serial)) break;

            uint now = Time::Now;
            int delta = int(now - last);
            last = now;

            g_hold = WhyHeld();
            if (g_hold != Hold::Running) continue;

            if (!g_boxStarted) {
                g_boxStarted = true;
                g_run.openMapStarted = true;
                Storage::SaveRun(g_run);
            }

            if (now - lastGhostCheck >= 500) {
                lastGhostCheck = now;
                if (Game::IsWatchingOtherGhost()) {
                    g_spoiled = true;
                    Notify::Bad("Map spoiled", "Another player's ghost is loaded. Swap the map with a token, or take the fall.");
                    continue;
                }
            }

            // read the finish first. Tick first and a finish at 0.00 is gone.
            if (Game::IsFinishShown()) {
                if (!g_finishRead) {
                    int time = Game::GetFinishTime();
                    if (time > 0) {
                        g_finishRead = true;
                        OnFinish(time);
                        if (g_map is null || Stale(serial)) continue;
                    }
                }
            } else {
                g_finishRead = false;
            }

            g_boxLeftMs -= delta;
            g_timeOnMapMs += delta;

            // autosave, so a crash doesn't throw the box away
            if (now - lastSave >= 5000) {
                lastSave = now;
                g_run.openMapTimeMs = g_timeOnMapMs;
                Storage::SaveRun(g_run);
            }

            if (g_boxLeftMs <= 0) {
                g_boxLeftMs = 0;
                EndMap(Rules::OutcomeOfBoxEnd(Level(), g_bestMedal));
            }
        }
    }

    void OnFinish(int timeMs) {
        int level = Level();
        int medal = g_map.MedalFor(timeMs);

        if (g_bestTimeMs < 0 || timeMs < g_bestTimeMs) {
            g_bestTimeMs = timeMs;
        }

        if (medal > g_bestMedal) {
            g_bestMedal = medal;
        }

        if (!g_crown && Rules::CrownsOpen(level) && Rules::BeatsRecord(timeMs, g_map.worldRecord)) {
            g_crown = true;
            Notify::Good("Crown!", "You beat the world record of " + Words::DriveTime(g_map.worldRecord) + ".");
        }

        int outcome = Rules::OutcomeOfFinish(level, medal);
        if (outcome != Rules::OUTCOME_PLAYING) {
            EndMap(outcome);
            return;
        }

        if (!g_holdTold && Rules::CanHold(level, g_bestMedal)) {
            g_holdTold = true;
            Notify::Info("Hold secured", Words::Medal(g_bestMedal) + " keeps you on level " + level + ". Get "
                + Words::Medal(Rules::NeededMedal(level)) + " before the time runs out to climb.");
        }
    }

    MapResult@ LogMap(int outcome, bool interrupted) {
        MapResult@ result = g_run.Book(g_map, outcome, g_bestMedal, g_bestTimeMs, g_timeOnMapMs,
            g_crown, g_spoiled, interrupted);
        @g_map = null;
        return result;
    }

    void EndMap(int outcome) {
        if (!CanProcessMap()) return;

        int tokensBefore = g_run.standing.tokens;
        MapResult@ result = LogMap(outcome, false);

        if (g_run.standing.over) {
            EndRun();
            return;
        }

        Storage::SaveRun(g_run);

        int level = g_run.standing.level;
        if (outcome == Rules::OUTCOME_CLIMB) {
            Notify::Good("Climbed to level " + level, Words::Medal(result.bestMedal) + " in " + Words::DriveTime(result.bestTimeMs) + ".");
        } else if (outcome == Rules::OUTCOME_JUMP) {
            Notify::Good("Jumped to level " + level, Words::Medal(result.bestMedal) + " in " + Words::DriveTime(result.bestTimeMs) + ": two levels up.");
        } else if (outcome == Rules::OUTCOME_HOLD) {
            Notify::Info("Held level " + level, Words::Medal(result.bestMedal) + " was enough to stay.");
        } else if (outcome == Rules::OUTCOME_FALL) {
            Notify::Bad("Fell to level " + level, "Next map needs " + Words::Medal(Rules::NeededMedal(level)) + ".");
        }

        if (g_run.standing.tokens > tokensBefore) {
            Notify::Good("Skip token earned", "You now hold " + g_run.standing.tokens + ".");
        }

        startnew(SwitchMap);
    }

    void UseSkipToken() {
        if (!CanProcessMap()) return;
        if (!g_run.standing.SpendToken()) return;
        EndMap(Rules::OUTCOME_TOKEN_SKIP);
    }

    void TakeHold() {
        if (g_spoiled || !Rules::CanHold(Level(), g_bestMedal)) return;
        EndMap(Rules::OUTCOME_HOLD);
    }
}

void Main() {
    Assets::Load();
    Ladder::LoadSavedRun();
    Nadeo::SignIn();
}

void RenderMenu() {
    if (UI::MenuItem("\\$4cf" + Icons::SortAmountAsc + "\\$z Random Map Ladder", "Climb a ladder of random TMX maps", Setting_WindowOpen)) {
        Setting_WindowOpen = !Setting_WindowOpen;
    }
}

void Render() {
    Window::Render();
}
