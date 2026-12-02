#import "DuoControlsView.h"
#include <Limelight.h>
#include <math.h>

@interface DuoTrackpad : UIView
@property(nonatomic) BOOL inputEnabled;
- (void)setButton:(int)button pressed:(BOOL)pressed;
- (void)releaseAllInputs;
@end

@implementation DuoTrackpad {
    NSMutableSet<UITouch *> *_touches;
    CGPoint _lastPoint;
    CGPoint _startPoint;
    CGFloat _deltaX, _deltaY, _scroll;
    NSUInteger _peakCount;
    BOOL _moved, _dragging;
    unsigned int _buttons;
    NSTimer *_dragTimer;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.multipleTouchEnabled = YES;
        self.backgroundColor = [UIColor colorWithWhite:0.16 alpha:1];
        self.layer.cornerRadius = 12;
        self.accessibilityLabel = @"Trackpad: tap to click, two fingers to scroll or right click, hold to drag";
        _touches = [NSMutableSet set];
        UILabel *hint = [[UILabel alloc] init];
        hint.text = @"Trackpad · two-finger scroll · hold to drag";
        hint.textColor = UIColor.lightGrayColor;
        hint.font = [UIFont systemFontOfSize:12];
        hint.textAlignment = NSTextAlignmentCenter;
        hint.userInteractionEnabled = NO;
        hint.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:hint];
        [NSLayoutConstraint activateConstraints:@[
            [hint.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
            [hint.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
            [hint.widthAnchor constraintLessThanOrEqualToAnchor:self.widthAnchor constant:-12]
        ]];
    }
    return self;
}

- (CGPoint)centroid {
    CGPoint p = CGPointZero;
    for (UITouch *touch in _touches) {
        CGPoint q = [touch locationInView:self];
        p.x += q.x; p.y += q.y;
    }
    if (_touches.count) { p.x /= _touches.count; p.y /= _touches.count; }
    return p;
}

- (void)setButton:(int)button pressed:(BOOL)pressed {
    unsigned int bit = 1u << button;
    if (pressed && !self.inputEnabled) return;
    if (((_buttons & bit) != 0) == pressed) return;
    if (pressed) _buttons |= bit; else _buttons &= ~bit;
    LiSendMouseButtonEvent(pressed ? BUTTON_ACTION_PRESS : BUTTON_ACTION_RELEASE, button);
}

- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.inputEnabled) return;
    BOOL fresh = _touches.count == 0;
    [_touches unionSet:touches];
    _lastPoint = _startPoint = [self centroid];
    if (fresh) {
        _startPoint = _lastPoint;
        _moved = NO;
        _peakCount = 0;
        _deltaX = _deltaY = _scroll = 0;
        __weak DuoTrackpad *weakSelf = self;
        _dragTimer = [NSTimer scheduledTimerWithTimeInterval:0.45 repeats:NO block:^(NSTimer *timer) {
            DuoTrackpad *pad = weakSelf;
            if (pad && pad->_touches.count == 1 && !pad->_moved && pad->_peakCount == 1 &&
                !(pad->_buttons & (1u << BUTTON_LEFT))) {
                pad->_dragging = YES;
                [pad setButton:BUTTON_LEFT pressed:YES];
            }
        }];
    }
    _peakCount = MAX(_peakCount, _touches.count);
    if (_touches.count > 1) {
        [_dragTimer invalidate]; _dragTimer = nil;
        if (_dragging) { [self setButton:BUTTON_LEFT pressed:NO]; _dragging = NO; }
    }
}

- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!self.inputEnabled || !_touches.count) return;
    CGPoint p = [self centroid];
    CGFloat dx = p.x - _lastPoint.x, dy = p.y - _lastPoint.y;
    if (hypot(p.x - _startPoint.x, p.y - _startPoint.y) > 5) {
        _moved = YES;
        [_dragTimer invalidate]; _dragTimer = nil;
    }
    if (_touches.count == 1) {
        _deltaX += dx * 2; _deltaY += dy * 2;
        int x = (int)_deltaX, y = (int)_deltaY;
        if (x || y) { LiSendMouseMoveEvent(x, y); _deltaX -= x; _deltaY -= y; }
    } else if (_touches.count == 2) {
        // Measure movement independently of the initial second-finger position.
        if (fabs(dx) + fabs(dy) > 0.5) _moved = YES;
        _scroll += dy * 10;
        int scroll = (int)_scroll;
        if (scroll) { LiSendHighResScrollEvent(scroll); _scroll -= scroll; }
    }
    _lastPoint = p;
}

- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (!_touches.count) return;
    [_dragTimer invalidate]; _dragTimer = nil;
    [_touches minusSet:touches];
    if (!_touches.count) {
        if (_dragging) {
            [self setButton:BUTTON_LEFT pressed:NO]; _dragging = NO;
        } else if (!_moved && self.inputEnabled && _peakCount <= 2) {
            int button = _peakCount == 2 ? BUTTON_RIGHT : BUTTON_LEFT;
            // Don't release a button held by the separate mouse button controls.
            if (!(_buttons & (1u << button))) {
                [self setButton:button pressed:YES];
                [self setButton:button pressed:NO];
            }
        }
    } else {
        _lastPoint = _startPoint = [self centroid];
    }
}

- (void)touchesCancelled:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    [self releaseAllInputs];
}

- (void)releaseAllInputs {
    [_dragTimer invalidate]; _dragTimer = nil;
    for (int button = 1; button <= 5; button++) [self setButton:button pressed:NO];
    [_touches removeAllObjects];
    _dragging = NO; _moved = YES;
}
@end

@implementation DuoControlsView {
    UIStackView *_content;
    UIStackView *_keyboard;
    DuoTrackpad *_trackpad;
    NSMutableDictionary<NSNumber *, NSNumber *> *_heldKeys;
    NSMutableDictionary<NSNumber *, NSNumber *> *_modifiers;
    NSMutableArray<UIButton *> *_modifierButtons;
}

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor colorWithWhite:0.08 alpha:1];
        _heldKeys = [NSMutableDictionary dictionary];
        _modifiers = [NSMutableDictionary dictionary];
        _modifierButtons = [NSMutableArray array];
        _content = [[UIStackView alloc] init];
        _content.axis = UILayoutConstraintAxisVertical;
        _content.spacing = 6;
        _content.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_content];
        [NSLayoutConstraint activateConstraints:@[
            [_content.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:8],
            [_content.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-8],
            [_content.topAnchor constraintEqualToAnchor:self.topAnchor constant:8],
            [_content.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-8]
        ]];

        UISegmentedControl *tabs = [[UISegmentedControl alloc] initWithItems:@[@"Keyboard + Trackpad", @"Trackpad"]];
        tabs.selectedSegmentIndex = 0;
        [tabs addTarget:self action:@selector(changeTab:) forControlEvents:UIControlEventValueChanged];
        [_content addArrangedSubview:tabs];

        _keyboard = [[UIStackView alloc] init];
        _keyboard.axis = UILayoutConstraintAxisVertical;
        _keyboard.distribution = UIStackViewDistributionFillEqually;
        _keyboard.spacing = 4;
        [_content addArrangedSubview:_keyboard];
        NSLayoutConstraint *keyboardHeight = [_keyboard.heightAnchor constraintEqualToAnchor:self.heightAnchor multiplier:0.58];
        keyboardHeight.priority = 750;
        keyboardHeight.active = YES;
        [self addRow:@[@"Esc", @"1", @"2", @"3", @"4", @"5", @"6", @"7", @"8", @"9", @"0", @"⌫"]
                 codes:@[@0x1B, @0x31, @0x32, @0x33, @0x34, @0x35, @0x36, @0x37, @0x38, @0x39, @0x30, @0x08]];
        [self addRow:@[@"Tab", @"Q", @"W", @"E", @"R", @"T", @"Y", @"U", @"I", @"O", @"P"]
                 codes:@[@0x09, @0x51, @0x57, @0x45, @0x52, @0x54, @0x59, @0x55, @0x49, @0x4F, @0x50]];
        [self addRow:@[@"Shift", @"A", @"S", @"D", @"F", @"G", @"H", @"J", @"K", @"L", @"Enter"]
                 codes:@[@0xA0, @0x41, @0x53, @0x44, @0x46, @0x47, @0x48, @0x4A, @0x4B, @0x4C, @0x0D]];
        [self addRow:@[@"Ctrl", @"Z", @"X", @"C", @"V", @"B", @"N", @"M", @",", @".", @"/"]
                 codes:@[@0xA2, @0x5A, @0x58, @0x43, @0x56, @0x42, @0x4E, @0x4D, @0xBC, @0xBE, @0xBF]];
        [self addRow:@[@"`", @"-", @"=", @"[", @"]", @"\\", @";", @"'", @"F1", @"F2"]
                 codes:@[@0xC0, @0xBD, @0xBB, @0xDB, @0xDD, @0xDC, @0xBA, @0xDE, @0x70, @0x71]];
        [self addRow:@[@"Alt", @"Win", @"Space", @"←", @"↑", @"↓", @"→", @"Del"]
                 codes:@[@0xA4, @0x5B, @0x20, @0x25, @0x26, @0x28, @0x27, @0x2E]];

        _trackpad = [[DuoTrackpad alloc] initWithFrame:CGRectZero];
        [_content addArrangedSubview:_trackpad];
        [_trackpad setContentHuggingPriority:200 forAxis:UILayoutConstraintAxisVertical];
        UIStackView *buttons = [self row];
        for (NSNumber *button in @[@(BUTTON_LEFT), @(BUTTON_RIGHT)]) {
            UIButton *b = [self button:button.intValue == BUTTON_LEFT ? @"Left click" : @"Right click" code:button.intValue];
            [b addTarget:self action:@selector(mouseDown:) forControlEvents:UIControlEventTouchDown];
            [b addTarget:self action:@selector(mouseUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
            [buttons addArrangedSubview:b];
        }
        [buttons.heightAnchor constraintEqualToConstant:32].active = YES;
        [_content addArrangedSubview:buttons];
    }
    return self;
}

- (UIStackView *)row {
    UIStackView *row = [[UIStackView alloc] init];
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 4;
    return row;
}

- (UIButton *)button:(NSString *)title code:(NSInteger)code {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
    [b setTitle:title forState:UIControlStateNormal];
    b.tag = code;
    b.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    b.titleLabel.adjustsFontSizeToFitWidth = YES;
    b.titleLabel.minimumScaleFactor = 0.6;
    b.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1];
    b.layer.cornerRadius = 5;
    b.accessibilityLabel = title;
    b.exclusiveTouch = NO;
    return b;
}

- (int)modifierForKey:(NSInteger)key {
    switch (key) {
        case 0xA0: return MODIFIER_SHIFT;
        case 0xA2: return MODIFIER_CTRL;
        case 0xA4: return MODIFIER_ALT;
        case 0x5B: return MODIFIER_META;
        default: return 0;
    }
}

- (char)modifierFlags {
    char flags = 0;
    for (NSNumber *flag in _modifiers.allValues) flags |= flag.charValue;
    return flags;
}

- (void)addRow:(NSArray<NSString *> *)titles codes:(NSArray<NSNumber *> *)codes {
    UIStackView *row = [self row];
    for (NSUInteger i = 0; i < titles.count; i++) {
        UIButton *b = [self button:titles[i] code:codes[i].integerValue];
        if ([self modifierForKey:b.tag]) {
            [_modifierButtons addObject:b];
            [b addTarget:self action:@selector(toggleModifier:) forControlEvents:UIControlEventTouchUpInside];
        } else {
            [b addTarget:self action:@selector(keyDown:) forControlEvents:UIControlEventTouchDown];
            [b addTarget:self action:@selector(keyUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
        }
        [row addArrangedSubview:b];
    }
    [_keyboard addArrangedSubview:row];
}

- (void)keyDown:(UIButton *)button {
    if (!self.inputEnabled || _heldKeys[@(button.tag)]) return;
    char flags = [self modifierFlags];
    _heldKeys[@(button.tag)] = @(flags);
    button.backgroundColor = UIColor.systemBlueColor;
    LiSendKeyboardEvent(0x8000 | button.tag, KEY_ACTION_DOWN, flags);
}

- (void)keyUp:(UIButton *)button {
    if (_heldKeys[@(button.tag)]) {
        LiSendKeyboardEvent(0x8000 | button.tag, KEY_ACTION_UP, [self modifierFlags]);
        [_heldKeys removeObjectForKey:@(button.tag)];
    }
    button.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1];
}

- (void)toggleModifier:(UIButton *)button {
    if (!self.inputEnabled) return;
    BOOL down = _modifiers[@(button.tag)] == nil;
    if (down) _modifiers[@(button.tag)] = @([self modifierForKey:button.tag]);
    else [_modifiers removeObjectForKey:@(button.tag)];
    LiSendKeyboardEvent(0x8000 | button.tag, down ? KEY_ACTION_DOWN : KEY_ACTION_UP, [self modifierFlags]);
    button.selected = down;
    button.backgroundColor = down ? UIColor.systemBlueColor : [UIColor colorWithWhite:0.22 alpha:1];
}

- (void)mouseDown:(UIButton *)button { [_trackpad setButton:(int)button.tag pressed:YES]; }
- (void)mouseUp:(UIButton *)button { [_trackpad setButton:(int)button.tag pressed:NO]; }

- (void)changeTab:(UISegmentedControl *)sender {
    [self releaseAllInputs];
    _keyboard.hidden = sender.selectedSegmentIndex == 1;
}

- (void)setInputEnabled:(BOOL)inputEnabled {
    if (!inputEnabled) [self releaseAllInputs];
    _inputEnabled = inputEnabled;
    _trackpad.inputEnabled = inputEnabled;
    self.userInteractionEnabled = inputEnabled;
    self.alpha = inputEnabled ? 1 : 0.5;
}

- (void)releaseAllInputs {
    for (NSNumber *key in _heldKeys.allKeys) LiSendKeyboardEvent(0x8000 | key.intValue, KEY_ACTION_UP, 0);
    [_heldKeys removeAllObjects];
    for (NSNumber *key in _modifiers.allKeys) LiSendKeyboardEvent(0x8000 | key.intValue, KEY_ACTION_UP, 0);
    [_modifiers removeAllObjects];
    for (UIStackView *row in _keyboard.arrangedSubviews) {
        for (UIButton *button in row.arrangedSubviews) {
            button.selected = NO;
            button.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1];
        }
    }
    [_trackpad releaseAllInputs];
}
@end
