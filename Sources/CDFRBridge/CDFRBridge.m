#import "CDFRBridge.h"

// Private DFRFoundation symbols
extern void DFRSystemModalShowsCloseBoxWhenFrontMost(BOOL shows);
extern void DFRElementSetControlStripPresenceForIdentifier(NSTouchBarItemIdentifier identifier, BOOL present);

// Private NSTouchBar system-modal & Control Strip SPIs
@interface NSTouchBar (PrivateDFR)
+ (void)presentSystemModalTouchBar:(NSTouchBar *)touchBar
                         placement:(long long)placement
              systemTrayItemIdentifier:(NSTouchBarItemIdentifier)identifier;
+ (void)dismissSystemModalTouchBar:(NSTouchBar *)touchBar;
@end

@interface NSTouchBarItem (PrivateDFR)
+ (void)addSystemTrayItem:(NSTouchBarItem *)item;
+ (void)removeSystemTrayItem:(NSTouchBarItem *)item;
@end

void TTTSetSystemModalShowsCloseBoxWhenFrontMost(BOOL showsCloseBox) {
    DFRSystemModalShowsCloseBoxWhenFrontMost(showsCloseBox);
}

void TTTPresentSystemModalTouchBar(NSTouchBar *touchBar,
                                     NSTouchBarItemIdentifier identifier,
                                     BOOL fullWidth) {
    // placement 1 = full width (hides Control Strip), 0 = app region
    long long placement = fullWidth ? 1 : 0;
    if ([NSTouchBar respondsToSelector:@selector(presentSystemModalTouchBar:placement:systemTrayItemIdentifier:)]) {
        [NSTouchBar presentSystemModalTouchBar:touchBar
                                     placement:placement
                      systemTrayItemIdentifier:identifier];
    }
}

void TTTDismissSystemModalTouchBar(NSTouchBar *touchBar) {
    if ([NSTouchBar respondsToSelector:@selector(dismissSystemModalTouchBar:)]) {
        [NSTouchBar dismissSystemModalTouchBar:touchBar];
    }
}

void TTTAddControlStripItem(NSTouchBarItem *item) {
    if ([NSTouchBarItem respondsToSelector:@selector(addSystemTrayItem:)]) {
        [NSTouchBarItem addSystemTrayItem:item];
    }
}

void TTTRemoveControlStripItem(NSTouchBarItem *item) {
    if ([NSTouchBarItem respondsToSelector:@selector(removeSystemTrayItem:)]) {
        [NSTouchBarItem removeSystemTrayItem:item];
    }
}

void TTTSetControlStripPresence(NSTouchBarItemIdentifier identifier, BOOL present) {
    DFRElementSetControlStripPresenceForIdentifier(identifier, present);
}
