namespace Words {
    array<string> MEDAL_NAMES = {"no medal", "Bronze", "Silver", "Gold", "Author"};

    // one label per OUTCOME_, keep them in order
    array<string> OUTCOME_NAMES = {"", "Climbed", "Jumped two levels", "Held the level", "Fell", "Skipped",
        "Skipped as broken", "Would not load", "Run ended here"};

    string Medal(int medal) {
        return MEDAL_NAMES[medal];
    }

    string Outcome(int outcome) {
        return OUTCOME_NAMES[outcome];
    }

    string DriveTime(int ms) {
        if (ms <= 0) return "none";
        return Time::Format(int64(ms));
    }

    string Clock(int ms) {
        if (ms < 0) ms = 0;
        int seconds = (ms + 999) / 1000;
        int hours = seconds / 3600;
        int minutes = (seconds % 3600) / 60;
        int rest = seconds % 60;
        string restText = (rest < 10 ? "0" : "") + rest;
        if (hours > 0) return hours + ":" + (minutes < 10 ? "0" : "") + minutes + ":" + restText;
        return minutes + ":" + restText;
    }

    string Countdown(int ms) {
        if (ms < 0) ms = 0;
        int hundredths = (ms / 10) % 100;
        int seconds = (ms / 1000) % 60;
        int minutes = ms / 60000;
        return (minutes < 10 ? "0" : "") + minutes + ":" + (seconds < 10 ? "0" : "") + seconds
            + "." + (hundredths < 10 ? "0" : "") + hundredths;
    }

    string Short(const string &in text, int most) {
        if (text.Length <= most) return text;
        return text.SubStr(0, most - 3) + "...";
    }

    string Factor(int tenths) {
        if (tenths % 10 == 0) return "" + (tenths / 10);
        return (tenths / 10) + "." + (tenths % 10);
    }

    string Plural(int count, const string &in one, const string &in many) {
        return count + " " + (count == 1 ? one : many);
    }

    string Day(int64 stamp) {
        if (stamp <= 0) return "";
        return Time::FormatString("%d %B %Y", stamp);
    }
}

namespace Notify {
    const vec4 GOOD = vec4(0.10f, 0.45f, 0.20f, 0.95f);
    const vec4 BAD = vec4(0.60f, 0.15f, 0.12f, 0.95f);

    void Info(const string &in title, const string &in text) {
        UI::ShowNotification(title, text, 6000);
    }

    void Good(const string &in title, const string &in text) {
        UI::ShowNotification(title, text, GOOD, 6000);
    }

    void Bad(const string &in title, const string &in text) {
        UI::ShowNotification(title, text, BAD, 8000);
    }

    void Error(const string &in text) {
        warn(text);
        UI::ShowNotification("Random Map Ladder", text, BAD, 10000);
    }
}
