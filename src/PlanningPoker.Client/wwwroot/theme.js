(() => {
    const key = "pointing-poker.theme";
    const root = document.documentElement;
    const system = window.matchMedia("(prefers-color-scheme: dark)");
    let preference;

    try {
        preference = localStorage.getItem(key);
    } catch {
        // Storage may be disabled. The toggle still works on this page.
    }

    function applyTheme() {
        root.dataset.theme = preference || (system.matches ? "dark" : "light");
    }

    applyTheme();
    system.addEventListener("change", applyTheme);

    window.togglePokerTheme = () => {
        preference = root.dataset.theme === "dark" ? "light" : "dark";
        applyTheme();
        try {
            localStorage.setItem(key, preference);
        } catch {
            // Keep the in-memory preference.
        }
    };
})();
window.openPokerGuide = () => document.getElementById("guide").showModal();
