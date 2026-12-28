// A click on a map marker opens the page of that gage. This is only for a
// mouse: the map is one image for a screen reader, and the tables have the
// same links for a keyboard.
document.querySelectorAll("svg.map g.gage[data-href]").forEach(function (g) {
  g.addEventListener("click", function () {
    window.location.href = g.getAttribute("data-href");
  });
});
