(function () {
  const storageKey = "cloudtape-language";

  const translations = {
    en: {
      "meta.title": "CloudTape - iCloud Drive Music Player",
      "meta.description": "Shuffle your own music from iCloud Drive in one tap. Choose your folder once. No subscription required.",
      "nav.download": "View on the App Store",
      "support.favorites": "Does the same song always play first?",
      "support.order": "Shuffle plays favorites in random order first, then the remaining tracks. If only one track has a heart, it starts first when available. Tap the heart again to remove it from favorites.",
      "nav.home": "Home",
      "nav.privacy": "Privacy",
      "nav.privacyPolicy": "Privacy Policy",
      "nav.support": "Support",
      "footer.tagline": "Made for owned music libraries.",
      "home.eyebrow": "iCloud Drive music player",
      "home.tagline": "One tap. Shuffle from the first track.",
      "home.intro": "Choose your music folder in iCloud Drive or Files once. Next time, open CloudTape and tap Shuffle. No subscription, sign-up or ads.",
      "home.featuresEyebrow": "Features",
      "home.featuresTitle": "Built for a personal library.",
      "home.feature1Title": "Your own music",
      "home.feature1Body": "Choose your music folder in Files. Tracks in iCloud Drive may take a moment to download.",
      "home.feature2Title": "Favorites first",
      "home.feature2Body": "Tap the heart on a song. Shuffle plays your favorites in random order before moving on to the rest.",
      "home.feature3Title": "Keep listening",
      "home.feature3Body": "Playback continues in the background. Pause or skip a track from the Lock Screen.",
      "home.screenshotsEyebrow": "Screenshots",
      "home.screenshotsTitle": "Real screenshots from the demo library.",
      "home.linksTitle": "Links",
      "home.githubLink": "GitHub repository",
      "privacy.title": "Privacy Policy",
      "privacy.updated": "Last updated: May 20, 2026",
      "privacy.overviewTitle": "Overview",
      "privacy.overviewBody": "CloudTape is designed as a private, local-first music player for audio files selected from iCloud Drive or the iOS Files app.",
      "privacy.dataTitle": "Data Collection",
      "privacy.dataBody": "CloudTape does not include analytics, advertising SDKs, account systems, or third-party tracking. The app does not sell personal data.",
      "privacy.fileTitle": "File Access",
      "privacy.fileBody": "CloudTape only accesses folders and files that you choose through iOS document picker permissions. The app may store a security-scoped bookmark so it can reopen the selected folder later.",
      "privacy.contactTitle": "Contact",
      "privacy.contactBody": "For privacy questions, use the",
      "privacy.supportPage": "Support page",
      "privacy.contactSuffix": "for contact details.",
      "support.title": "Support",
      "support.intro": "Choose a folder containing your music in Files. Next time, open CloudTape and tap Shuffle to start listening.",
      "support.checksTitle": "Common Checks",
      "support.check1": "Confirm the selected folder is available in iCloud Drive or Files.",
      "support.check2": "If a track is still in iCloud, download it in Files and try again. You may need an internet connection.",
      "support.check3": "If folder access stops working, choose the folder again in the app.",
      "support.check4": "Make sure the file format is supported by iOS playback.",
      "support.contactTitle": "Contact",
      "support.contactBody": "Open an issue on GitHub and include your iOS version and the steps to reproduce the problem. Issues are public. Leave out personal information, file paths and private audio."
    },
    ja: {
      "meta.title": "CloudTape - iCloud Drive 音楽プレイヤー",
      "meta.description": "iCloud Driveにある自分の音楽を、ひと押しで最初の曲からシャッフル。初回にフォルダを選ぶだけ。サブスクは不要です。",
      "nav.download": "App Storeで見る",
      "support.favorites": "毎回同じ曲から始まるときは",
      "support.order": "ランダム再生では、お気に入りを先にシャッフルしてから残りの曲に移ります。ハートが1曲だけなら、再生できる限りその曲から始まります。ハートをもう一度押すと解除できます。",
      "nav.home": "ホーム",
      "nav.privacy": "プライバシー",
      "nav.privacyPolicy": "プライバシーポリシー",
      "nav.support": "サポート",
      "footer.tagline": "自分の音源を持つ人のための音楽プレイヤー。",
      "home.eyebrow": "iCloud Drive 音楽プレイヤー",
      "home.tagline": "ひと押しで、最初の曲からランダム再生。",
      "home.intro": "iCloud Driveや「ファイル」にある音楽フォルダを初回に選ぶだけ。次からはアプリを開いてひと押し。サブスクもアカウント登録も不要です。",
      "home.featuresEyebrow": "特徴",
      "home.featuresTitle": "個人の音楽ライブラリに寄り添う設計。",
      "home.feature1Title": "手持ちの曲をそのまま",
      "home.feature1Body": "「ファイル」で音楽フォルダを選びます。iCloud Driveの曲はダウンロードに時間がかかることがあります。",
      "home.feature2Title": "お気に入りから再生",
      "home.feature2Body": "曲のハートをタップしておくと、お気に入りをランダムに一巡してから残りの曲を再生します。",
      "home.feature3Title": "画面を閉じても",
      "home.feature3Body": "バックグラウンドでも再生が続きます。一時停止や曲送りはロック画面から操作できます。",
      "home.screenshotsEyebrow": "スクリーンショット",
      "home.screenshotsTitle": "デモライブラリで撮影した実画面。",
      "home.linksTitle": "リンク",
      "home.githubLink": "GitHub リポジトリ",
      "privacy.title": "プライバシーポリシー",
      "privacy.updated": "最終更新日: 2026年5月20日",
      "privacy.overviewTitle": "概要",
      "privacy.overviewBody": "CloudTape は、iCloud Drive または iOS の Files アプリで選択した音楽ファイルを再生する、プライベートでローカル優先の音楽プレイヤーです。",
      "privacy.dataTitle": "データ収集",
      "privacy.dataBody": "CloudTape には、分析、広告 SDK、アカウント機能、第三者トラッキングは含まれていません。個人データの販売も行いません。",
      "privacy.fileTitle": "ファイルアクセス",
      "privacy.fileBody": "CloudTape がアクセスするのは、iOS のフォルダ選択でユーザーが明示的に選んだフォルダとファイルだけです。次回以降に同じフォルダを開けるよう、security-scoped bookmark を保存する場合があります。",
      "privacy.contactTitle": "連絡先",
      "privacy.contactBody": "プライバシーに関する問い合わせは、",
      "privacy.supportPage": "サポートページ",
      "privacy.contactSuffix": "をご確認ください。",
      "support.title": "サポート",
      "support.intro": "初回は「ファイル」から曲の入ったフォルダを選びます。次からはCloudTapeを開いて、ランダム再生ボタンをひと押ししてください。",
      "support.checksTitle": "よくある確認項目",
      "support.check1": "選択したフォルダが iCloud Drive または Files で利用可能か確認してください。",
      "support.check2": "iCloudの曲が再生できないときは、通信環境を確認し、「ファイル」で端末にダウンロードしてからもう一度お試しください。",
      "support.check3": "フォルダにアクセスできなくなった場合は、アプリ内でもう一度フォルダを選び直してください。",
      "support.check4": "音声ファイル形式が iOS の再生に対応しているか確認してください。",
      "support.contactTitle": "連絡先",
      "support.contactBody": "GitHubのIssueにiOSのバージョンと再現手順をお知らせください。投稿は公開されるため、個人情報、ファイルパス、私的な音源は載せないでください。"
    }
  };

  function savedLanguage() {
    try {
      const value = localStorage.getItem(storageKey);
      return value === "ja" || value === "en" ? value : null;
    } catch (_error) {
      return null;
    }
  }

  function preferredLanguage() {
    const stored = savedLanguage();
    if (stored) return stored;
    return navigator.language && navigator.language.toLowerCase().startsWith("ja") ? "ja" : "en";
  }

  function setLanguage(language) {
    const dictionary = translations[language] || translations.en;
    document.documentElement.lang = language;
    document.querySelectorAll("[data-screen]").forEach((image) => {
      image.dataset.en ||= image.alt;
      image.alt = image.dataset[language];
      image.src = `assets/screens/${language}/${image.dataset.screen}.png`;
    });

    document.querySelectorAll("[data-i18n]").forEach((element) => {
      const key = element.getAttribute("data-i18n");
      if (key && dictionary[key]) {
        element.textContent = dictionary[key];
      }
    });

    const title = dictionary["meta.title"];
    if (title && document.body.querySelector("[data-i18n='home.tagline']")) {
      document.title = title;
    }

    const description = document.querySelector("meta[name='description']");
    if (description && dictionary["meta.description"]) {
      description.setAttribute("content", dictionary["meta.description"]);
    }

    document.querySelectorAll("[data-language-option]").forEach((button) => {
      const isSelected = button.getAttribute("data-language-option") === language;
      button.setAttribute("aria-pressed", String(isSelected));
    });

    try {
      localStorage.setItem(storageKey, language);
    } catch (_error) {
      // Ignore storage failures; the current page still updates.
    }
  }

  document.querySelectorAll("[data-language-option]").forEach((button) => {
    button.addEventListener("click", () => {
      const language = button.getAttribute("data-language-option");
      if (language === "ja" || language === "en") {
        setLanguage(language);
      }
    });
  });

  setLanguage(preferredLanguage());
})();
