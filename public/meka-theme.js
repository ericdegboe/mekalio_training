// Apply the saved theme before the first paint, including on static error pages.
(function() {
  try {
    var t = localStorage.getItem("mekalio_theme");
    document.documentElement.setAttribute("data-theme", t === "light" ? "light" : "dark");
  } catch (e) {
    document.documentElement.setAttribute("data-theme", "dark");
  }
})();
