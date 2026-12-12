// Most of this file is adapted from RMC:
// https://github.com/GreepTheSheep/openplanet-MXRandom (GPL-3.0)

namespace Game {
    const uint LOAD_COOLDOWN_MS = 2500;
    const string ERR_NO_ACCESS = "This account can't load maps. Standard or Club access is needed.";
    const string ERR_EDITOR_OPEN = "The map editor is open. Close it first so you don't lose work.";
    bool g_loadingMap = false;

    bool IsLoadingMap() {
        return g_loadingMap;
    }

    bool CanPlayMaps() {
        return Permissions::PlayLocalMap();
    }

    bool IsEditorOpen() {
        return GetApp().Editor !is null;   // would drop unsaved editor work
    }

    bool IsMapLoaded() {
        CGameCtnApp@ app = GetApp();
        return app.RootMap !is null && app.CurrentPlayground !is null;
    }

    bool IsMapCorrect(const string &in mapUid) {
        CGameCtnApp@ app = GetApp();
        if (app.RootMap is null || app.CurrentPlayground is null) return false;
        return app.RootMap.IdName == mapUid;
    }

    bool IsLoadingScreen() {
        CGameCtnApp@ app = GetApp();

        if (app.Network !is null) {
            auto scriptApi = app.Network.PlaygroundClientScriptAPI;
            if (scriptApi !is null && scriptApi.IsLoadingScreen) return true;
        }

        auto script = app.PlaygroundScript;
        if (script is null) return false;

        auto manager = script.UIManager;
        return manager !is null && manager.HoldLoadingScreen;
    }

    bool IsPauseMenuOpen() {
        CTrackMania@ app = cast<CTrackMania>(GetApp());
        if (app is null || app.ManiaPlanetScriptAPI is null) return false;
        return app.ManiaPlanetScriptAPI.ActiveContext_InGameMenuDisplayed;
    }

    void ClosePauseMenu() {
        if (!IsPauseMenuOpen()) return;
        CSmArenaClient@ playground = cast<CSmArenaClient>(GetApp().CurrentPlayground);
        if (playground is null || playground.Interface is null) return;
        if (playground.Interface.ManialinkScriptHandler is null) return;
        playground.Interface.ManialinkScriptHandler.CloseInGameMenu(CGameScriptHandlerPlaygroundInterface::EInGameMenuResult::Resume);
    }

    uint PlaygroundGameTime() {
        CGameCtnApp@ app = GetApp();
        if (app.Network is null) return uint(-1);
        auto handler = app.Network.PlaygroundInterfaceScriptHandler;
        if (handler is null) return uint(-1);
        return uint(handler.GameTime);
    }

    bool IsPlayerReady() {
        CGameCtnApp@ app = GetApp();
        auto playground = cast<CGamePlayground>(app.CurrentPlayground);
        if (playground is null || playground.GameTerminals.Length == 0) return false;

        CGameTerminal@ terminal = playground.GameTerminals[0];
        if (terminal is null) return false;
        if (terminal.UISequence_Current != SGamePlaygroundUIConfig::EUISequence::Playing) return false;

        auto player = cast<CSmPlayer>(terminal.ControlledPlayer);
        uint gameTime = PlaygroundGameTime();
        if (player is null || player.StartTime < 0 || player.StartTime > int(gameTime)) return false;

        auto script = cast<CSmScriptPlayer>(player.ScriptAPI);
        if (script is null || script.Post == CSmScriptPlayer::EPost::Char) return false;

        return true;
    }

    bool IsFinishShown() {
        CGameCtnApp@ app = GetApp();
        auto playground = cast<CSmArenaClient>(app.CurrentPlayground);
        if (playground is null || playground.GameTerminals.Length == 0) return false;
        if (playground.GameTerminals[0] is null) return false;
        auto sequence = playground.GameTerminals[0].UISequence_Current;
        return sequence == SGamePlaygroundUIConfig::EUISequence::Finish
            || sequence == SGamePlaygroundUIConfig::EUISequence::UIInteraction;
    }

    // release the ghost when you're done with it.
    int GetFinishTime() {
        if (!IsMapLoaded() || !IsFinishShown()) return -1;

        CGameCtnApp@ app = GetApp();
        auto playground = cast<CSmArenaClient>(app.CurrentPlayground);
        auto script = cast<CSmArenaRulesMode>(app.PlaygroundScript);
        if (script is null) return -1;
        auto player = cast<CSmPlayer>(playground.GameTerminals[0].ControlledPlayer);
        if (player is null) return -1;

        auto playerScript = cast<CSmScriptPlayer>(player.ScriptAPI);
        if (playerScript is null) return -1;

        int time = -1;
        auto ghost = script.Ghost_RetrieveFromPlayer(playerScript);

        if (ghost !is null) {
            if (ghost.Result !is null && ghost.Result.Time > 0 && ghost.Result.Time < uint(-1)) time = int(ghost.Result.Time);
            if (script.DataFileMgr !is null) script.DataFileMgr.Ghost_Release(ghost.Id);
        }

        return time;
    }

    // WR and author ghosts only. Your own PB ghost doesn't spoil anything.
    bool IsWatchingOtherGhost() {
        if (!IsMapLoaded()) return false;
        CGameCtnApp@ app = GetApp();
        if (app.LocalPlayerInfo is null) return false;

        string playerName = app.LocalPlayerInfo.Name;
        playerName = playerName.ToLower();
        if (playerName == "") return false;

        if (app.PlaygroundScript is null || app.PlaygroundScript.DataFileMgr is null) return false;
        auto dataManager = app.PlaygroundScript.DataFileMgr;

        bool hasClones = false;
        if (app.RootMap.MapInfo !is null) hasClones = app.RootMap.MapInfo.TMObjective_NbClones > 0;

        for (uint i = 0; i < dataManager.Ghosts.Length; i++) {
            // on maps with clones the first ghost is the map's own.
            if (hasClones && i == 0) continue;

            CGameGhostScript@ ghost = dataManager.Ghosts[i];
            if (ghost is null) continue;

            string ghostName = ghost.Nickname;
            if (ghostName.ToLower() == playerName) continue;

            // $7FA prefixes every player ghost name
            if (ghostName.Contains("$7FA")) continue;
            if (ghostName.ToLower().Contains("personal best")) continue;

            return true;
        }

        return false;
    }

    void LoadMap(const string &in url) {
        if (g_loadingMap) return;

        if (!CanPlayMaps()) {
            Notify::Error(ERR_NO_ACCESS);
            return;
        }
        if (IsEditorOpen()) {
            Notify::Error(ERR_EDITOR_OPEN);
            return;
        }

        g_loadingMap = true;

        try {
            ClosePauseMenu();

            CTrackMania@ app = cast<CTrackMania>(GetApp());
            app.BackToMainMenu();   // the game won't swap a map from inside one

            while (app.Switcher.ModuleStack.Length == 0) {
                yield();
            }

            while (!app.ManiaTitleControlScriptAPI.IsReady) {
                yield(); // Wait until the title API can take the map
            }

            trace("loading " + url);
            app.ManiaTitleControlScriptAPI.PlayMap(url, "", "");

            const uint start = Time::Now;
            while (Time::Now < start + LOAD_COOLDOWN_MS || IsLoadingScreen()) {
                yield(); // Wait out the game's own map-switch cooldown
            }
        } catch {
            Notify::Error("The map could not be loaded: " + getExceptionInfo());
        }

        g_loadingMap = false;
    }
}
