#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/// Controls whether the system shows a close box on the left of a system-modal Touch Bar.
FOUNDATION_EXPORT void TTTSetSystemModalShowsCloseBoxWhenFrontMost(BOOL showsCloseBox);

/// Presents a Touch Bar in the system-modal slot.
/// @param fullWidth When YES, expands across the entire Touch Bar (covering the Control Strip).
FOUNDATION_EXPORT void TTTPresentSystemModalTouchBar(NSTouchBar *touchBar,
                                                     NSTouchBarItemIdentifier identifier,
                                                     BOOL fullWidth);

/// Dismisses a previously presented system-modal Touch Bar.
FOUNDATION_EXPORT void TTTDismissSystemModalTouchBar(NSTouchBar *touchBar);

/// Registers/updates a Control Strip tray item in the right-hand system area.
FOUNDATION_EXPORT void TTTAddControlStripItem(NSTouchBarItem *item);
FOUNDATION_EXPORT void TTTRemoveControlStripItem(NSTouchBarItem *item);
FOUNDATION_EXPORT void TTTSetControlStripPresence(NSTouchBarItemIdentifier identifier, BOOL present);

NS_ASSUME_NONNULL_END
