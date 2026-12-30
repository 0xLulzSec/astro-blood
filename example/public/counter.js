// Island components for the example site. Each registers a factory
// with the astro-blood loader; hydration timing comes from the
// directive rendered by the server (client:load/visible/idle).
AstroBlood.register("counter", (el, props) => {
  let count = props.start || 0;
  const btn = el.querySelector("button");
  btn.textContent = "Count: " + count;
  btn.addEventListener("click", () => { count += 1; btn.textContent = "Count: " + count; });
});
AstroBlood.register("clock", (el) => {
  el.innerHTML = "<p class=\"clock\">Hydrated when visible: " + new Date().toLocaleTimeString() + "</p>";
});
AstroBlood.register("note", (el, props) => {
  el.innerHTML = "<p class=\"note\">" + (props.text || "hydrated") + "</p>";
});
