// KiKiTalk: Element manda a los iPhone y Android a una página que pide
// descargar la app. Esto le indica que use la versión web también en el celular.
try {
  sessionStorage.setItem("skip_mobile_redirect", "true");
} catch (e) {
  // Si el navegador no deja usar sessionStorage, Element sigue como siempre.
}
