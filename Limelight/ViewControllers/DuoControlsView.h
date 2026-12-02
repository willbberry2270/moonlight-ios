#import <UIKit/UIKit.h>

/// An embedded keyboard and relative trackpad. All events use the existing stream.
@interface DuoControlsView : UIView
@property(nonatomic, getter=isInputEnabled) BOOL inputEnabled;
- (void)releaseAllInputs;
@end
