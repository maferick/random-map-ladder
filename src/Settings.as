[Setting hidden]
float Setting_TimeFactor = 6.0f;

[Setting hidden]
int Setting_TimeMinSeconds = 120;

[Setting hidden]
int Setting_TimeMaxSeconds = 600;

[Setting category="Window" name="Show the buttons while the Openplanet overlay is hidden" description="Off: the buttons only show when the overlay is open (F3). The timer, the level and the map always show during a run."]
bool Setting_AlwaysShowButtons = false;

[Setting category="Window" name="Show the medal times to drive"]
bool Setting_ShowGoals = true;

[Setting category="Window" name="Show the climb chart during a run"]
bool Setting_ChartDuringRun = true;

[Setting hidden]
bool Setting_WindowOpen = true;

namespace Settings {
    Rules::TimeBox@ TimeBox() {
        Rules::TimeBox@ box = Rules::TimeBox();
        box.factorTenths = int(Math::Round(Setting_TimeFactor * 10.0f));
        box.minMs = Setting_TimeMinSeconds * 1000;
        box.maxMs = Setting_TimeMaxSeconds * 1000;
        box.Clamp();
        return box;
    }

    void BackToStandard() {
        Setting_TimeFactor = float(Rules::BOX_FACTOR_TENTHS) / 10.0f;
        Setting_TimeMinSeconds = Rules::BOX_MIN_MS / 1000;
        Setting_TimeMaxSeconds = Rules::BOX_MAX_MS / 1000;
    }

    int Snap(int value, int step) {
        return ((value + step / 2) / step) * step;
    }

    void ExampleRow(Rules::TimeBox@ box, int authorTimeMs) {
        UI::TableNextRow();
        UI::TableNextColumn();
        UI::TextDisabled("Author time " + Words::Clock(authorTimeMs));
        UI::TableNextColumn();
        UI::Text(Words::Clock(Rules::BoxTimeMs(Rules::FIRST_LEVEL, authorTimeMs, box)));
    }
}

[SettingsTab name="Time per map" order="1" icon="ClockO"]
void RenderTimeSettings() {
    UI::TextWrapped("How long you get on a map. A run keeps the time it started with, so a change here counts from your next run.");
    UI::Dummy(vec2(0, 4 * UI::GetScale()));

    float factor = UI::SliderFloat("Times the author time", Setting_TimeFactor,
        float(Rules::BOX_FACTOR_MIN_TENTHS) / 10.0f, float(Rules::BOX_FACTOR_MAX_TENTHS) / 10.0f, "%.1f");
    Setting_TimeFactor = Math::Round(factor * 2.0f) / 2.0f;

    // steps of 15 s, shown as m:ss
    int least = UI::SliderInt("Shortest time", Setting_TimeMinSeconds, 30, 600, Words::Clock(Setting_TimeMinSeconds * 1000));
    Setting_TimeMinSeconds = Math::Clamp(Settings::Snap(least, 15), 30, 600);
    UI::SetItemTooltip("A short map still gets at least this long.");

    int most = UI::SliderInt("Longest time", Setting_TimeMaxSeconds, 60, 1800, Words::Clock(Setting_TimeMaxSeconds * 1000));
    Setting_TimeMaxSeconds = Math::Clamp(Settings::Snap(most, 15), 60, 1800);
    if (Setting_TimeMaxSeconds < Setting_TimeMinSeconds) Setting_TimeMaxSeconds = Setting_TimeMinSeconds;
    UI::SetItemTooltip("Never above this.");

    Rules::TimeBox@ box = Settings::TimeBox();

    UI::Dummy(vec2(0, 4 * UI::GetScale()));
    UI::Text("What that gives you on a map");
    if (UI::BeginTable("examples", 2, UI::TableFlags::SizingFixedFit)) {
        Settings::ExampleRow(box, 15000);
        Settings::ExampleRow(box, 30000);
        Settings::ExampleRow(box, 45000);
        Settings::ExampleRow(box, 90000);
        Settings::ExampleRow(box, 180000);
        UI::EndTable();
    }
    UI::TextDisabled("From level " + (Rules::AUTHOR_LEVEL + 1) + " the time gets shorter with every level.");

    UI::Dummy(vec2(0, 4 * UI::GetScale()));
    if (box.IsStandard()) UI::TextDisabled("These are the standard numbers."); else {
        UI::PushStyleColor(UI::Col::Text, Window::WARN);
        UI::TextWrapped("These are your own numbers. Runs played with them are marked as such. The standard is "
            + Window::TimeInWords(Rules::TimeBox()) + ".");
        UI::PopStyleColor();
        if (UI::Button("Back to the standard")) Settings::BackToStandard();
    }
}
