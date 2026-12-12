namespace Rules {
    const int MEDAL_NONE = 0;
    const int MEDAL_BRONZE = 1;
    const int MEDAL_SILVER = 2;
    const int MEDAL_GOLD = 3;
    const int MEDAL_AUTHOR = 4;

    const int OUTCOME_PLAYING = 0;
    const int OUTCOME_CLIMB = 1;
    const int OUTCOME_JUMP = 2;
    const int OUTCOME_HOLD = 3;
    const int OUTCOME_FALL = 4;
    const int OUTCOME_TOKEN_SKIP = 5;
    const int OUTCOME_BROKEN_SKIP = 6;
    const int OUTCOME_FORCE_SWITCH = 7;
    const int OUTCOME_RUN_ENDED = 8;

    const int FIRST_LEVEL = 1;
    const int AUTHOR_LEVEL = 10;
    const int FIRST_HOLD_LEVEL = 4;

    const int BOX_MIN_MS = 2 * 60 * 1000;
    const int BOX_MAX_MS = 10 * 60 * 1000;
    const int BOX_FACTOR_TENTHS = 60;        // 6.0x the author time
    const int SHRINK_STEP_TENTHS = 5;
    const int SHRINK_FLOOR_TENTHS = 20;

    const int BOX_FACTOR_MIN_TENTHS = 20;
    const int BOX_FACTOR_MAX_TENTHS = 150;
    const int BOX_MIN_FLOOR = 30 * 1000;
    const int BOX_MAX_CEILING = 30 * 60 * 1000;

    const int START_TOKENS = 1;
    const int MAX_TOKENS = 3;
    const int TOKEN_EVERY_CLEARED = 5;

    int NeededMedal(int level) {
        if (level <= 3) return MEDAL_BRONZE;
        if (level <= 6) return MEDAL_SILVER;
        if (level <= 9) return MEDAL_GOLD;
        return MEDAL_AUTHOR;
    }

    int HoldMedal(int level) {
        if (level < FIRST_HOLD_LEVEL) return MEDAL_NONE;
        return NeededMedal(level) - 1;
    }

    class TimeBox {
        int factorTenths = BOX_FACTOR_TENTHS;
        int minMs = BOX_MIN_MS;
        int maxMs = BOX_MAX_MS;

        bool IsStandard() {
            return factorTenths == BOX_FACTOR_TENTHS && minMs == BOX_MIN_MS && maxMs == BOX_MAX_MS;
        }

        void Clamp() {
            if (factorTenths < BOX_FACTOR_MIN_TENTHS) factorTenths = BOX_FACTOR_MIN_TENTHS;
            if (factorTenths > BOX_FACTOR_MAX_TENTHS) factorTenths = BOX_FACTOR_MAX_TENTHS;
            if (minMs < BOX_MIN_FLOOR) minMs = BOX_MIN_FLOOR;
            if (minMs > BOX_MAX_CEILING) minMs = BOX_MAX_CEILING;
            if (maxMs > BOX_MAX_CEILING) maxMs = BOX_MAX_CEILING;
            if (maxMs < minMs) maxMs = minMs;
        }
    }

    int BoxFactorTenths(int level, int baseTenths = BOX_FACTOR_TENTHS) {
        if (level <= AUTHOR_LEVEL) return baseTenths;
        int floor = baseTenths < SHRINK_FLOOR_TENTHS ? baseTenths : SHRINK_FLOOR_TENTHS;
        int factor = baseTenths - SHRINK_STEP_TENTHS * (level - AUTHOR_LEVEL);
        if (factor < floor) return floor;
        return factor;
    }

    int BoxTimeMs(int level, int authorTimeMs, TimeBox@ box = null) {
        int base = box is null ? BOX_FACTOR_TENTHS : box.factorTenths;
        int least = box is null ? BOX_MIN_MS : box.minMs;
        int most = box is null ? BOX_MAX_MS : box.maxMs;
        int factor = BoxFactorTenths(level, base);

        int time = authorTimeMs * factor / 10;
        if (time < least) return least;
        if (time > most) return most;
        return time;
    }

    // TM's own medal ratios, rounded up to the second.
    int DefaultMedalTime(int medal, int authorTimeMs) {
        if (medal == MEDAL_AUTHOR) return authorTimeMs;
        int percent = 0;
        if (medal == MEDAL_GOLD) percent = 106;
        else if (medal == MEDAL_SILVER) percent = 120;
        else if (medal == MEDAL_BRONZE) percent = 150;
        else {
            return -1;
        }
        int scaled = authorTimeMs * percent / 100;
        return (scaled / 1000 + 1) * 1000;
    }

    // like RMC: a medal that got easier than the author time falls back, a harder one stays.
    int LadderMedalTime(int medal, int authorTimeMs, int mapMedalTimeMs) {
        int byDefault = DefaultMedalTime(medal, authorTimeMs);
        if (medal == MEDAL_AUTHOR) return authorTimeMs;
        if (mapMedalTimeMs <= 0) return byDefault;
        if (mapMedalTimeMs < byDefault) return byDefault;
        return mapMedalTimeMs;
    }

    bool IsMedalEdited(int medal, int authorTimeMs, int mapMedalTimeMs) {
        if (medal == MEDAL_AUTHOR || mapMedalTimeMs <= 0) return false;
        return mapMedalTimeMs < DefaultMedalTime(medal, authorTimeMs);
    }

    int MedalForTime(int timeMs, int authorMs, int goldMs, int silverMs, int bronzeMs) {
        if (timeMs <= 0) return MEDAL_NONE;
        if (timeMs <= authorMs) return MEDAL_AUTHOR;
        if (timeMs <= goldMs) return MEDAL_GOLD;
        if (timeMs <= silverMs) return MEDAL_SILVER;
        if (timeMs <= bronzeMs) return MEDAL_BRONZE;
        return MEDAL_NONE;
    }

    int OutcomeOfFinish(int level, int medal) {
        int need = NeededMedal(level);
        if (medal >= need + 2) return OUTCOME_JUMP;
        if (medal >= need) return OUTCOME_CLIMB;
        return OUTCOME_PLAYING;
    }

    int OutcomeOfBoxEnd(int level, int bestMedal) {
        if (CanHold(level, bestMedal)) return OUTCOME_HOLD;
        return OUTCOME_FALL;
    }

    bool CanHold(int level, int bestMedal) {
        int hold = HoldMedal(level);
        return hold != MEDAL_NONE && bestMedal >= hold;
    }

    int LevelAfter(int level, int outcome) {
        if (outcome == OUTCOME_CLIMB) return level + 1;
        if (outcome == OUTCOME_JUMP) return level + 2;
        if (outcome == OUTCOME_FALL) return level - 1;
        return level;
    }

    bool IsCleared(int outcome) {
        return outcome == OUTCOME_CLIMB || outcome == OUTCOME_JUMP;
    }

    bool IsChartStep(int outcome) {
        return outcome == OUTCOME_CLIMB || outcome == OUTCOME_JUMP
            || outcome == OUTCOME_HOLD || outcome == OUTCOME_FALL;
    }

    bool CountsTime(int outcome) {
        return outcome != OUTCOME_BROKEN_SKIP && outcome != OUTCOME_FORCE_SWITCH;
    }

    // clearedNow already counts the map you just cleared
    int TokensAfterClear(int tokens, int clearedNow) {
        if (clearedNow > 0 && clearedNow % TOKEN_EVERY_CLEARED == 0 && tokens < MAX_TOKENS) return tokens + 1;
        return tokens;
    }

    int ClearsUntilNextToken(int cleared) {
        return TOKEN_EVERY_CLEARED - (cleared % TOKEN_EVERY_CLEARED);
    }

    bool CrownsOpen(int level) {
        return level >= AUTHOR_LEVEL;
    }

    // A crown needs strictly under the WR. A tie doesn't count.
    bool BeatsRecord(int timeMs, int worldRecordMs) {
        return timeMs > 0 && worldRecordMs > 0 && timeMs < worldRecordMs;
    }

    class Standing {
        int level = FIRST_LEVEL;
        int peakLevel = FIRST_LEVEL;
        int cleared = 0;
        int crowns = 0;
        int tokens = START_TOKENS;
        int totalTimeMs = 0;
        bool over = false;

        bool SpendToken() {
            if (tokens <= 0 || over) return false;
            tokens--;
            return true;
        }

        void Apply(int outcome, bool crown, int timeSpentMs) {
            if (over || outcome == OUTCOME_PLAYING) return;
            if (CountsTime(outcome) && timeSpentMs > 0) totalTimeMs += timeSpentMs;
            if (crown) crowns++;
            if (IsCleared(outcome)) {
                cleared++;
                tokens = TokensAfterClear(tokens, cleared);
            }

            level = LevelAfter(level, outcome);
            if (level > peakLevel) peakLevel = level;
            if (level < FIRST_LEVEL) {
                level = 0;
                over = true;
            }
            if (outcome == OUTCOME_RUN_ENDED) over = true;
        }
    }

    int CompareScore(Standing@ a, Standing@ b) {
        if (a.peakLevel != b.peakLevel) return a.peakLevel > b.peakLevel ? 1 : -1;
        if (a.crowns != b.crowns) return a.crowns > b.crowns ? 1 : -1;
        if (a.cleared != b.cleared) return a.cleared > b.cleared ? 1 : -1;
        if (a.totalTimeMs != b.totalTimeMs) return a.totalTimeMs < b.totalTimeMs ? 1 : -1;
        return 0;
    }
}

