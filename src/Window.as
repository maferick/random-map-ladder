namespace Window {
    enum Ask {
        Nothing,
        SkipBroken,
        GiveUp,
        Stop
    }

    Ask g_ask = Ask::Nothing;

    const vec4 WARN = vec4(1.0f, 0.55f, 0.10f, 1.0f);
    const vec4 SKIP = vec4(0.45f, 0.62f, 1.0f, 1.0f);

    // the timer font draws about 1.3x taller than its size says, these look right
    const float TIMER_SIZE = 32;
    const float COUNTER_SIZE = 20;

    const float RED = 0.0f;
    const float ORANGE = 0.155f;
    const float GREEN = 0.33f;

    void Render() {
        if (!Setting_WindowOpen) return;

        // start screen only shows with the overlay open, the rest always do
        if (Ladder::g_phase == Ladder::Phase::Idle && !UI::IsOverlayShown()) return;

        bool playing = Ladder::g_phase == Ladder::Phase::Playing;
        int flags = UI::WindowFlags::NoCollapse | UI::WindowFlags::NoResize | UI::WindowFlags::NoDocking;

        if (playing) flags |= UI::WindowFlags::NoTitleBar | UI::WindowFlags::AlwaysAutoResize; else {
            UI::SetNextWindowSize(400, 0, UI::Cond::Always);
        }

        if (UI::Begin("Random Map Ladder", Setting_WindowOpen, flags)) {
            if (playing) RenderRun(); else if (Ladder::g_phase == Ladder::Phase::Finished) RenderEnd(); else {
                RenderStart();
            }
        }
        UI::End();
    }


    void Caption(const string &in text) {
        UI::PushStyleColor(UI::Col::Text, UI::GetStyleColor(UI::Col::TextDisabled));
        UI::TextWrapped(text);
        UI::PopStyleColor();
    }

    void Line(const vec4 &in color, const string &in text) {
        UI::PushStyleColor(UI::Col::Text, color);
        UI::Text(text);
        UI::PopStyleColor();
    }

    void Heading(const string &in text, float size) {
        UI::PushFontSize(size);
        UI::Text(text);
        UI::PopFontSize();
    }

    void Digits(const string &in text, float size, bool dimmed = false) {
        if (Assets::g_timerFont !is null) UI::PushFont(Assets::g_timerFont, size); else {
            UI::PushFontSize(size);
        }

        if (dimmed) UI::TextDisabled(text); else {
            UI::Text(text);
        }

        if (Assets::g_timerFont !is null) {
            UI::PopFont();
            UI::Dummy(vec2(0, size * 0.25f * UI::GetScale()));
        } else {
            UI::PopFontSize();
        }
    }

    bool ColorButton(const string &in label, float hue, const vec2 &in size = vec2()) {
        UI::PushStyleColor(UI::Col::Button, UI::HSV(hue, 0.6f, 0.6f));
        UI::PushStyleColor(UI::Col::ButtonHovered, UI::HSV(hue, 0.7f, 0.7f));
        UI::PushStyleColor(UI::Col::ButtonActive, UI::HSV(hue, 0.8f, 0.8f));
        bool pressed = UI::Button(label, size);
        UI::PopStyleColor(3);
        return pressed;
    }

    void Chip(const string &in text) {
        vec4 color = vec4(0.26f, 0.26f, 0.26f, 1.0f);
        UI::PushStyleColor(UI::Col::Button, color);
        UI::PushStyleColor(UI::Col::ButtonHovered, color);
        UI::PushStyleColor(UI::Col::ButtonActive, color);
        UI::Button(text);
        UI::PopStyleColor(3);
    }

    void Picture(UI::Texture@ texture, float size) {
        if (texture is null) return;
        UI::Image(texture, vec2(size * UI::GetScale()));
        UI::SameLine();
    }

    void Counter(UI::Texture@ picture, const string &in icon, const vec4 &in iconColor,
                 const string &in name, const string &in value, const string &in tip) {
        UI::BeginGroup();

        if (picture !is null) Picture(picture, 40); else if (icon != "") {
            UI::PushFontSize(34);
            Line(iconColor, icon);
            UI::PopFontSize();
            UI::SameLine();
        }

        UI::BeginGroup();
        UI::PushFontSize(12);
        UI::TextDisabled(name);
        UI::PopFontSize();
        Digits(value, COUNTER_SIZE);
        UI::EndGroup();

        UI::EndGroup();
        if (tip != "") UI::SetItemTooltip(tip);
    }

    void NextCounter() {
        UI::SameLine(0, 18 * UI::GetScale());
    }

    void RenderScore(Run@ run) {
        Rules::Standing@ standing = run.standing;
        int medal = Rules::NeededMedal(standing.peakLevel);

        Counter(Assets::Medal(medal), "", vec4(), "Highest level", "" + standing.peakLevel,
            "Level " + standing.peakLevel + " needs the " + Words::Medal(medal) + " medal.");
        NextCounter();
        Counter(Assets::g_crown, "", vec4(), "Crowns", "" + standing.crowns,
            "Earned from level " + Rules::AUTHOR_LEVEL + ".");
        NextCounter();
        Counter(null, "", vec4(), "Maps cleared", "" + standing.cleared, "");
        NextCounter();
        Counter(null, "", vec4(), "Time", Words::Clock(standing.totalTimeMs), "");
    }

    void OwnTimeNote(Run@ run) {
        if (run.box.IsStandard()) return;
        Caption("Played with your own time per map: " + TimeInWords(run.box) + ".");
    }


    void RenderStart() {
        UI::TextWrapped("You get a random map and a clock. Drive the medal of your level before the clock runs out and you go up a level. Run out of time and you go down one. Drop below level 1 and the run is over.");
        UI::TextWrapped("How high can you get?");

        UI::Separator();

        string blocked = Ladder::WhyNotStart();
        Run@ unfinished = Ladder::g_unfinished;

        if (unfinished !is null) {
            UI::Text("You have an unfinished run");
            Caption("On level " + unfinished.standing.level + ", with "
                + Words::Plural(unfinished.standing.tokens, "skip token", "skip tokens") + ".");
            RenderScore(unfinished);

            if (unfinished.history.Length > 0 && unfinished.history[unfinished.history.Length - 1].interrupted) Caption("The map you were on when the run stopped counted as a fall.");

            UI::BeginDisabled(blocked != "");
            if (ColorButton(Icons::Play + " Continue the run", GREEN)) Ladder::Continue();
            UI::EndDisabled();
            UI::SameLine();
            if (UI::Button("End it here")) Ladder::EndUnfinished();
            UI::SetItemTooltip("Ends the run for good.");
        } else {
            UI::BeginDisabled(blocked != "");
            if (ColorButton(Icons::Play + " Start a run", GREEN)) Ladder::StartNew();
            UI::EndDisabled();
        }

        if (blocked != "") {
            UI::PushStyleColor(UI::Col::Text, WARN);
            UI::TextWrapped(blocked);
            UI::PopStyleColor();
        }

        Rules::TimeBox@ box = unfinished !is null ? unfinished.box : Settings::TimeBox();
        Caption("Time per map: " + TimeInWords(box) + "." + (box.IsStandard() ? "" : " This is your own setting."));
        UI::SetItemTooltip("Change it under Settings > Random Map Ladder.");

        UI::Separator();
        RenderBest(false);

        UI::Separator();
        if (UI::CollapsingHeader("How it works")) RenderRules();
    }

    void RenderBest(bool afterRun) {
        Run@ best = Storage::PersonalBest();
        string day = best is null ? "" : Words::Day(best.endedAt);

        UI::Text(afterRun ? "Your best run so far" : "Your best run");
        if (day != "") {
            UI::SameLine();
            UI::TextDisabled(day);
        }

        if (best is null) {
            Caption("No finished run yet. Your best run and its climb chart will show here.");
            return;
        }

        RenderScore(best);
        OwnTimeNote(best);
        Chart::Draw(best, 110);
    }

    string TimeInWords(Rules::TimeBox@ box) {
        return Words::Factor(box.factorTenths) + " times the author time of the map, at least "
            + Words::Clock(box.minMs) + " and at most " + Words::Clock(box.maxMs);
    }

    void Explain(const string &in title, const string &in text) {
        UI::Dummy(vec2(0, 2 * UI::GetScale()));
        UI::Text(title);
        Caption(text);
    }

    void MedalLine(int medal, const string &in levels) {
        Picture(Assets::Medal(medal), 18);
        UI::Text(levels);
        UI::SameLine();
        UI::TextDisabled(Words::Medal(medal));
    }

    void RenderRules() {
        Rules::TimeBox@ box = Settings::TimeBox();

        UI::Text("The medal you need");
        MedalLine(Rules::MEDAL_BRONZE, "Levels 1 to 3");
        MedalLine(Rules::MEDAL_SILVER, "Levels 4 to 6");
        MedalLine(Rules::MEDAL_GOLD, "Levels 7 to 9");
        MedalLine(Rules::MEDAL_AUTHOR, "Level 10 and up");

        Explain("How long do I get?",
            TimeInWords(box) + ". Drive the map as often as you like in that time. The clock waits in the pause menu and while a map loads.");
        if (!box.IsStandard()) {
            UI::PushStyleColor(UI::Col::Text, WARN);
            UI::TextWrapped("This is your own setting. The standard is " + TimeInWords(Rules::TimeBox()) + ".");
            UI::PopStyleColor();
        }
        Explain("You drive the medal",
            "You go up a level and the next map loads right away.");
        Explain("You are much faster than needed",
            "Two medals better, such as Gold on a Bronze level, takes you up two levels at once.");
        Explain("You just miss it",
            "From level 4, one medal less than needed is enough to stay where you are when the time is up.");
        Explain("The time is up",
            "You go down a level. On level 1 that is the end of the run.");
        Explain("You do not like the map",
            "A skip token gets you another one. You start with 1 and earn one for every 5 maps you beat, up to 3. A map that is broken can be skipped for free.");
        Explain("Above level 10",
            "The time gets shorter with every level. You also see the world record of each map: beat it and you earn a crown.");
        Explain("No peeking",
            "Watching another player's ghost spoils the map. Skip it, or it counts as a fall.");
        Explain("Stopping halfway",
            "You can save a run and go on later. The map you were on counts as a fall.");
        Explain("Which run is the best?",
            "The one that got highest. Between equal runs: most crowns, then most maps beaten, then least time.");
    }


    void RenderRun() {
        Run@ run = Ladder::g_run;
        if (run is null) return;

        Maps::MapInfo@ map = Ladder::g_map;
        bool buttons = Setting_AlwaysShowButtons || UI::IsOverlayShown();

        // min width so the timer doesn't chop
        UI::Dummy(vec2(240 * UI::GetScale(), 0));

        if (buttons) {
            RenderStopRow();
            UI::Separator();
        }

        RenderTimer(map);
        UI::Separator();
        RenderCounters(run);
        UI::Separator();
        RenderMap(run, map);

        if (buttons) {
            UI::Separator();
            RenderRunButtons(run, map);
        }

        if (Setting_ChartDuringRun) {
            UI::Separator();
            Chart::Draw(run, 64);
        }
    }

    void RenderStopRow() {
        if (g_ask != Ask::Stop) {
            if (ColorButton(Icons::Times + " Stop", RED)) g_ask = Ask::Stop;
            UI::SetItemTooltip("Save it or end it.");
            return;
        }

        UI::Text("Stop the run?");
        if (UI::Button("Save for later")) {
            g_ask = Ask::Nothing;
            Ladder::SaveAndQuit();
        }
        UI::SetItemTooltip("Continue later. This map counts as a fall.");
        UI::SameLine();
        if (ColorButton("End the run", RED)) {
            g_ask = Ask::Nothing;
            Ladder::EndRunNow();
        }
        UI::SetItemTooltip("Counts with your highest level.");
        UI::SameLine();
        if (UI::Button("Back")) g_ask = Ask::Nothing;
    }

    void RenderTimer(Maps::MapInfo@ map) {
        if (map is null) {
            Digits("--:--.--", TIMER_SIZE, true);
            if (Ladder::g_searchTries >= 15 || Maps::g_tmxDown) {
                Line(WARN, Icons::ExclamationTriangle + " Trackmania Exchange may be down");
                UI::SetItemTooltip("Still looking for a map. Last answer: " + Maps::g_lastReject + ".");
            } else {
                UI::TextDisabled("Finding the next map...");
            }
            return;
        }

        Ladder::Hold hold = Ladder::g_hold;
        Digits(Words::Countdown(Ladder::g_boxLeftMs), TIMER_SIZE, hold != Ladder::Hold::Running);
        UI::SetItemTooltip("Total was " + Words::Clock(Ladder::g_boxTotalMs) + ".");

        UI::Text(Icons::Map + " " + Words::Clock(Ladder::g_timeOnMapMs));

        if (hold == Ladder::Hold::WrongMap) Line(WARN, Icons::ExclamationTriangle + " Not on the map of this run"); else if (hold == Ladder::Hold::Spoiled) {
            Line(WARN, Icons::ExclamationTriangle + " Map spoiled by a ghost");
            UI::SetItemTooltip("You watched someone else's ghost. Skip with a token, or take the fall.");
        } else if (hold == Ladder::Hold::PauseMenu) {
            UI::SameLine();
            UI::TextDisabled(Icons::Pause + " paused");
        } else if (hold == Ladder::Hold::WaitingForStart) {
            UI::SameLine();
            UI::TextDisabled("starts when you can drive");
        } else if (hold != Ladder::Hold::Running) {
            UI::SameLine();
            UI::TextDisabled("loading");
        }
    }

    void RenderCounters(Run@ run) {
        Rules::Standing@ standing = run.standing;
        int level = standing.level;
        int need = Rules::NeededMedal(level);

        Counter(Assets::Medal(need), "", vec4(), "Level", "" + level,
            "Level " + level + " needs the " + Words::Medal(need) + " medal.\nHighest level so far: " + standing.peakLevel + ".");

        NextCounter();
        string nextToken = standing.tokens >= Rules::MAX_TOKENS
            ? "You hold the most you can."
            : "The next one comes after " + Words::Plural(Rules::ClearsUntilNextToken(standing.cleared), "more cleared map", "more cleared maps") + ".";
        Counter(null, Icons::PlayCircleO, SKIP, "Skip tokens", "" + standing.tokens,
            "A skip token swaps the map for a new one on the same level.\n" + nextToken);

        NextCounter();
        Counter(Assets::g_crown, "", vec4(), "Crowns", "" + standing.crowns,
            Rules::CrownsOpen(level)
                ? "Beat the world record of a map to earn a crown."
                : "From level " + Rules::AUTHOR_LEVEL + ": beat the world record of a map to earn a crown.");
    }

    void RenderMap(Run@ run, Maps::MapInfo@ map) {
        if (map is null) {
            UI::TextDisabled("No map yet");
            return;
        }

        int level = run.standing.level;

        UI::Text(Words::Short(map.name, 34));
        if (map.name.Length > 34) UI::SetItemTooltip(map.name);
        UI::TextDisabled("by " + Words::Short(map.uploader, 30));

        if (map.tags.Length == 0) UI::TextDisabled("No tags"); else {
            for (uint i = 0; i < map.tags.Length && i < 3; i++) {
                if (i > 0) UI::SameLine();
                Chip(map.tags[i]);
            }
        }

        if (Setting_ShowGoals) RenderGoals(level, map);

        if (Ladder::g_bestTimeMs > 0) UI::Text("Your best: " + Words::DriveTime(Ladder::g_bestTimeMs) + " (" + Words::Medal(Ladder::g_bestMedal) + ")");

        if (Rules::CanHold(level, Ladder::g_bestMedal)) Line(Chart::STAY, Icons::Check + " Hold secured");
        if (Ladder::g_crown) Line(Chart::GOLD, Icons::Trophy + " Crown earned");
    }

    void RenderGoals(int level, Maps::MapInfo@ map) {
        int need = Rules::NeededMedal(level);

        if (UI::BeginTable("goals", 3, UI::TableFlags::SizingFixedFit)) {
            GoalRow(need, map.MedalTime(need), "climb", "Up one level.", map.IsMedalEdited(need));

            int jump = need + 2;
            if (jump <= Rules::MEDAL_AUTHOR) GoalRow(jump, map.MedalTime(jump), "jump", "Up two levels.", map.IsMedalEdited(jump));

            int hold = Rules::HoldMedal(level);
            if (hold != Rules::MEDAL_NONE) GoalRow(hold, map.MedalTime(hold), "hold", "Stay when the time runs out.", map.IsMedalEdited(hold));

            if (Rules::CrownsOpen(level) && map.worldRecord > 0) {
                UI::TableNextRow();
                UI::TableNextColumn();
                Picture(Assets::g_crown, 16);
                UI::Text("Record");
                UI::TableNextColumn();
                UI::Text(Words::DriveTime(map.worldRecord));
                UI::TableNextColumn();
                UI::TextDisabled("crown");
                UI::SetItemTooltip("You can climb without it.");
            }

            UI::EndTable();
        }
    }

    void GoalRow(int medal, int timeMs, const string &in effect, const string &in tip, bool edited) {
        UI::TableNextRow();
        UI::TableNextColumn();
        Picture(Assets::Medal(medal), 16);
        UI::Text(Words::Medal(medal));
        UI::TableNextColumn();
        UI::Text(Words::DriveTime(timeMs));
        UI::TableNextColumn();
        UI::TextDisabled(effect + (edited ? " " + Icons::Pencil : ""));
        UI::SetItemTooltip(tip + (edited
            ? "\nThe map's author made this medal harder than normal. The ladder uses Trackmania's default time for it."
            : ""));
    }

    void RenderRunButtons(Run@ run, Maps::MapInfo@ map) {
        if (g_ask == Ask::SkipBroken || g_ask == Ask::GiveUp) {
            RenderQuestion();
            return;
        }

        bool busy = Ladder::g_switching || map is null;
        Ladder::Hold hold = Ladder::g_hold;
        int tokens = run.standing.tokens;
        int level = run.standing.level;
        string skipLabel = Icons::PlayCircleO + " Skip (" + tokens + " left)";

        if (map !is null && hold == Ladder::Hold::WrongMap && !Ladder::g_switching) {
            UI::BeginDisabled(Game::IsLoadingMap());
            if (UI::Button("Return to the map")) startnew(Ladder::ReturnToMap);
            UI::EndDisabled();
            UI::SameLine();
            if (ColorButton("Map won't load", ORANGE)) Ladder::EndMap(Rules::OUTCOME_FORCE_SWITCH);
            UI::SetItemTooltip("New map here, for free.");
            return;
        }

        UI::BeginDisabled(tokens <= 0 || busy);
        if (UI::Button(skipLabel)) Ladder::UseSkipToken();
        UI::EndDisabled();
        UI::SetItemTooltip("Same level, costs a token.");

        if (map !is null && hold == Ladder::Hold::Spoiled) {
            UI::SameLine();
            UI::BeginDisabled(busy);
            if (ColorButton("Take the fall", RED)) Ladder::EndMap(Rules::OUTCOME_FALL);
            UI::EndDisabled();
            return;
        }

        int holdMedal = Rules::HoldMedal(level);
        if (holdMedal != Rules::MEDAL_NONE) {
            UI::SameLine();
            UI::BeginDisabled(busy || !Rules::CanHold(level, Ladder::g_bestMedal));
            if (ColorButton("Take " + Words::Medal(holdMedal), GREEN)) Ladder::TakeHold();
            UI::EndDisabled();
            UI::SetItemTooltip("Ends this map, keeps your level.");
        }

        UI::BeginDisabled(busy);
        if (ColorButton(Icons::PlayCircleO + " Skip broken map", ORANGE)) g_ask = Ask::SkipBroken;
        UI::SameLine();
        if (UI::Button("Give up")) g_ask = Ask::GiveUp;
        UI::SetItemTooltip("Take the fall now, no need to wait for the clock.");
        UI::EndDisabled();
    }

    void RenderQuestion() {
        if (g_ask == Ask::SkipBroken) {
            UI::Text("Skip this map as broken?");
            UI::TextDisabled("Only for a map that can't be finished.");
            if (ColorButton("Yes, skip it", ORANGE)) {
                g_ask = Ask::Nothing;
                Ladder::EndMap(Rules::OUTCOME_BROKEN_SKIP);
            }
        } else {
            int level = Ladder::Level();
            UI::Text("Give up this map?");
            UI::TextDisabled(level <= Rules::FIRST_LEVEL
                ? "You are on level 1: this ends the run."
                : "You drop to level " + (level - 1) + ".");
            if (ColorButton("Yes, take the fall", RED)) {
                g_ask = Ask::Nothing;
                Ladder::EndMap(Rules::OUTCOME_FALL);
            }
        }

        UI::SameLine();
        if (UI::Button("Back")) g_ask = Ask::Nothing;
    }


    void RenderEnd() {
        Run@ run = Ladder::g_run;
        if (run is null) return;
        g_ask = Ask::Nothing;

        Heading("Run over", 26);
        if (Ladder::g_newBest) {
            UI::SameLine();
            Line(Chart::UP, Icons::Trophy + " New personal best!");
        }

        RenderScore(run);
        OwnTimeNote(run);
        Chart::Draw(run, 130);
        Chart::Legend();

        if (!Ladder::g_newBest) {
            UI::Separator();
            RenderBest(true);
        }

        UI::Separator();
        if (UI::CollapsingHeader("The maps of this run")) RenderMapList(run);

        string blocked = Ladder::WhyNotStart();
        UI::BeginDisabled(blocked != "");
        if (ColorButton(Icons::Play + " Start a new run", GREEN)) Ladder::StartNew();
        UI::EndDisabled();
        UI::SameLine();
        if (UI::Button("Close")) Ladder::BackToStart();

        if (blocked != "") {
            UI::PushStyleColor(UI::Col::Text, WARN);
            UI::TextWrapped(blocked);
            UI::PopStyleColor();
        }
    }

    void RenderMapList(Run@ run) {
        if (run.history.Length == 0) {
            Caption("No maps were played.");
            return;
        }

        int flags = UI::TableFlags::RowBg | UI::TableFlags::SizingStretchProp;
        if (UI::BeginTable("maps", 3, flags)) {
            UI::TableSetupColumn("Level", UI::TableColumnFlags::WidthFixed, 40 * UI::GetScale());
            UI::TableSetupColumn("Map", UI::TableColumnFlags::WidthStretch);
            UI::TableSetupColumn("Result", UI::TableColumnFlags::WidthStretch);
            UI::TableHeadersRow();

            for (uint i = 0; i < run.history.Length; i++) {
                MapResult@ result = run.history[i];
                UI::TableNextRow();
                UI::TableNextColumn();
                UI::Text("" + result.levelBefore);
                UI::TableNextColumn();
                UI::TextWrapped(result.name);
                UI::TableNextColumn();

                string text = Words::Outcome(result.outcome);
                if (result.interrupted) text = "Fell (the run stopped on this map)";

                if (result.bestTimeMs > 0) text += ", " + Words::Medal(result.bestMedal) + " " + Words::DriveTime(result.bestTimeMs);

                if (result.crown) text += ", crown";

                if (result.spoiled) text += ", spoiled by a ghost";
                UI::TextWrapped(text);
            }

            UI::EndTable();
        }
    }
}
