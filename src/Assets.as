namespace Assets {
    UI::Font@ g_timerFont;
    UI::Texture@ g_bronze;
    UI::Texture@ g_silver;
    UI::Texture@ g_gold;
    UI::Texture@ g_author;
    UI::Texture@ g_crown;

    array<UI::Texture@> g_medalPics;   // indexed by the Rules::MEDAL_ constants

    void Load() {
        @g_timerFont = UI::LoadFont("src/Assets/Fonts/digital-7.mono.ttf", 32);
        @g_bronze = UI::LoadTexture("src/Assets/Images/Bronze.png");
        @g_silver = UI::LoadTexture("src/Assets/Images/Silver.png");
        @g_gold = UI::LoadTexture("src/Assets/Images/Gold.png");
        @g_author = UI::LoadTexture("src/Assets/Images/Author.png");
        @g_crown = UI::LoadTexture("src/Assets/Images/WRTrophy.png");

        g_medalPics.InsertLast(null);
        g_medalPics.InsertLast(g_bronze);
        g_medalPics.InsertLast(g_silver);
        g_medalPics.InsertLast(g_gold);
        g_medalPics.InsertLast(g_author);
    }

    UI::Texture@ Medal(int medal) {
        return g_medalPics[medal];
    }
}
