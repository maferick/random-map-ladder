namespace Chart {
    const vec4 BRONZE = vec4(0.80f, 0.50f, 0.25f, 1.0f);
    const vec4 SILVER = vec4(0.75f, 0.77f, 0.80f, 1.0f);
    const vec4 GOLD = vec4(0.95f, 0.76f, 0.15f, 1.0f);
    const vec4 AUTHOR = vec4(0.20f, 0.65f, 0.30f, 1.0f);

    const vec4 LINE = vec4(0.90f, 0.90f, 0.90f, 0.90f);
    const vec4 UP = vec4(0.35f, 0.80f, 0.40f, 1.0f);
    const vec4 STAY = vec4(0.85f, 0.75f, 0.30f, 1.0f);
    const vec4 DOWN = vec4(0.90f, 0.30f, 0.25f, 1.0f);
    const vec4 FRAME = vec4(1.0f, 1.0f, 1.0f, 0.25f);
    const vec4 GRAY = vec4(0.6f, 0.6f, 0.6f, 1.0f);

    vec4 MedalColor(int medal) {
        // same indexing as the Rules::MEDAL_ constants
        array<vec4> byMedal = { GRAY, BRONZE, SILVER, GOLD, AUTHOR };
        return byMedal[medal];
    }

    vec4 Faded(const vec4 &in color, float alpha) {
        return vec4(color.x, color.y, color.z, alpha);
    }

    vec4 StepColor(int outcome) {
        if (outcome == Rules::OUTCOME_FALL) return DOWN;

        if (outcome == Rules::OUTCOME_HOLD) return STAY;
        return UP;
    }

    void Draw(Run@ run, float height) {
        float scale = UI::GetScale();
        float width = UI::GetContentRegionAvail().x;
        if (width < 200 * scale) width = 200 * scale;
        height *= scale;

        // Reserve the spot with a Dummy, then draw at its screen position.
        vec2 origin = UI::GetCursorScreenPos();
        UI::Dummy(vec2(width, height));
        auto draw = UI::GetWindowDrawList();

        float padTop = 6 * scale;
        float padBottom = 6 * scale;
        float padLeft = 24 * scale;
        float padRight = 10 * scale;
        float plotWidth = width - padLeft - padRight;
        float plotHeight = height - padTop - padBottom;

        int topLevel = Math::Max(run.standing.peakLevel, Rules::AUTHOR_LEVEL) + 1;
        float levelHeight = plotHeight / float(topLevel);
        float bottomY = origin.y + padTop + plotHeight;
        float leftX = origin.x + padLeft;

        DrawBand(draw, leftX, plotWidth, bottomY, levelHeight, 1, 3, Rules::MEDAL_BRONZE, scale);
        DrawBand(draw, leftX, plotWidth, bottomY, levelHeight, 4, 6, Rules::MEDAL_SILVER, scale);
        DrawBand(draw, leftX, plotWidth, bottomY, levelHeight, 7, 9, Rules::MEDAL_GOLD, scale);
        DrawBand(draw, leftX, plotWidth, bottomY, levelHeight, Rules::AUTHOR_LEVEL, topLevel, Rules::MEDAL_AUTHOR, scale);

        draw.AddRect(vec4(leftX, origin.y + padTop, plotWidth, plotHeight), FRAME, 0.0f, 1.0f);

        array<int> levels;
        array<int> outcomes;
        array<bool> crowns;
        for (uint i = 0; i < run.history.Length; i++) {
            MapResult@ result = run.history[i];
            if (!Rules::IsChartStep(result.outcome)) continue;
            levels.InsertLast(result.levelAfter);
            outcomes.InsertLast(result.outcome);
            crowns.InsertLast(result.crown);
        }

        int slots = Math::Max(int(levels.Length), 12);
        float stepWidth = plotWidth / float(slots);

        vec2 previous = vec2(leftX, bottomY - levelHeight * float(Rules::FIRST_LEVEL));
        draw.AddCircleFilled(previous, 2.5f * scale, LINE);

        for (uint i = 0; i < levels.Length; i++) {
            vec2 point = vec2(leftX + stepWidth * float(i + 1), bottomY - levelHeight * float(levels[i]));
            draw.AddLine(previous, point, LINE, 1.5f * scale);
            previous = point;
        }

        for (uint i = 0; i < levels.Length; i++) {
            vec2 point = vec2(leftX + stepWidth * float(i + 1), bottomY - levelHeight * float(levels[i]));
            if (crowns[i]) draw.AddCircle(point, 5.5f * scale, GOLD, 0, 1.5f * scale);
            draw.AddCircleFilled(point, 3.0f * scale, StepColor(outcomes[i]));
        }
    }

    void DrawBand(UI::DrawList@ draw, float leftX, float plotWidth, float bottomY, float levelHeight,
                  int fromLevel, int toLevel, int medal, float scale) {
        // bands reach half a level up and down, so neighbouring levels touch
        float top = bottomY - levelHeight * (float(toLevel) + 0.5f);
        float bottom = bottomY - levelHeight * (float(fromLevel) - 0.5f);
        float limit = bottomY - levelHeight * float(toLevel);
        if (medal == Rules::MEDAL_AUTHOR) top = limit;

        draw.AddRectFilled(vec4(leftX, top, plotWidth, bottom - top), Faded(MedalColor(medal), 0.16f), 0.0f);
        float size = 11 * scale;
        float y = bottomY - levelHeight * float(fromLevel) - size / 2;
        draw.AddText(vec2(leftX - 20 * scale, y), Faded(MedalColor(medal), 0.95f), "" + fromLevel, null, size);
    }

    void Legend() {
        UI::PushStyleColor(UI::Col::Text, UI::GetStyleColor(UI::Col::TextDisabled));
        UI::TextWrapped("Left to right: your level after each map. The bands are the medals the levels need. Green dot: up. Yellow: held. Red: fell. Gold ring: crown.");
        UI::PopStyleColor();
    }
}
