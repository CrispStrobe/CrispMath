// lib/utils/browser_focus.dart

/// Keeps the browser's focus where it is when the mouse presses a button,
/// while [active]. Returns the function that ends this.
///
/// With a screen reader on, every button is an element of the page, and a
/// click moves the browser's focus to it although Flutter still has it in the
/// text field; what is typed next would be lost. Nothing to do elsewhere.
void Function() keepBrowserFocus(bool Function() active) => () {};

/// Whether the browser puts typed characters into a text field. Always true
/// outside of a browser.
bool browserTypesText() => true;
