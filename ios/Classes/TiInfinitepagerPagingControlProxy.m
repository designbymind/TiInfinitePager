#import "TiInfinitepagerViewProxy.h"
#import "TiBase.h"

@interface TiInfinitepagerBoundPagingControl : TiInfinitepagerIndicatorView
@property (nonatomic, readonly, getter=isVertical) BOOL vertical;
- (void)selectPage:(NSInteger)page animated:(BOOL)animated;
@end

@interface TiInfinitepagerPagingControl : TiInfinitepagerBoundPagingControl <TiInfinitepagerPagingControlObserver>
@end

@interface TiInfinitepagerNativePagingControl : TiInfinitepagerBoundPagingControl <TiInfinitepagerPagingControlObserver>
@end

@interface TiInfinitepagerPagingControlProxy : TiInfinitepagerIndicatorProxy
@end

@interface TiInfinitepagerNativePagingControlProxy : TiInfinitepagerPagingControlProxy
@end

@implementation TiInfinitepagerPagingControlProxy

- (void)_initWithProperties:(NSDictionary *)properties
{
  [self initializeProperty:@"direction" defaultValue:@"horizontal"];
  [super _initWithProperties:properties];
}

- (TiUIView *)newView
{
  return [[TiInfinitepagerPagingControl alloc] initWithFrame:CGRectZero];
}

@end

@implementation TiInfinitepagerNativePagingControlProxy

- (TiUIView *)newView
{
  return [[TiInfinitepagerNativePagingControl alloc] initWithFrame:CGRectZero];
}

@end

@implementation TiInfinitepagerBoundPagingControl {
  __weak TiInfinitepagerViewProxy *_pager;
}

- (void)setDirection_:(id)value
{
  BOOL vertical = [@"vertical" isEqual:value];
  if (!vertical && ![@"horizontal" isEqual:value]) {
    [self.proxy replaceValue:(_vertical ? @"vertical" : @"horizontal") forKey:@"direction" notification:NO];
    return;
  }
  if (vertical != _vertical) {
    _vertical = vertical;
    [self setNeedsLayout];
  }
}

- (void)setPager_:(id)value
{
  TiInfinitepagerViewProxy *pager = [value isKindOfClass:TiInfinitepagerViewProxy.class] ? value : nil;
  if (value != nil && value != NSNull.null && pager == nil) {
    NSLog(@"[TiInfinitePager] PagingControl.pager must be a TiInfinitePager view");
    [self.proxy replaceValue:nil forKey:@"pager" notification:NO];
  }
  if (pager == _pager) {
    return;
  }

  id<TiInfinitepagerPagingControlObserver> control = (id<TiInfinitepagerPagingControlObserver>)self;
  [_pager _detachPagingControl:control];
  _pager = pager;
  if (pager == nil) {
    [control updatePageCount:0 currentPage:0];
  } else {
    [pager _attachPagingControl:control];
  }
}

- (void)selectPage:(NSInteger)page animated:(BOOL)animated
{
  [_pager scrollToView:@[ @(page), @(animated) ]];
}

- (void)detachProxy
{
  TiThreadPerformOnMainThread(^{
    [self setPager_:nil];
  }, NO);
}

@end

@implementation TiInfinitepagerPagingControl {
  UIVisualEffectView *_background;
  UIBlurEffect *_defaultBackgroundEffect;
  UIStackView *_buttons;
  UIImage *_defaultDot;
  NSInteger _currentPage;
}

- (void)initializeState
{
  [super initializeState];
  _defaultBackgroundEffect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
  _background = [[UIVisualEffectView alloc] initWithEffect:_defaultBackgroundEffect];
  _background.userInteractionEnabled = NO;
  _background.clipsToBounds = YES;
  _background.hidden = YES;
  [self addSubview:_background];

  _buttons = [[UIStackView alloc] initWithFrame:CGRectZero];
  _buttons.distribution = UIStackViewDistributionFillEqually;
  _buttons.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
  [self addSubview:_buttons];

  _defaultDot = [UIImage systemImageNamed:@"circle.fill"
                       withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:8]];
}

- (void)layoutSubviews
{
  [super layoutSubviews];
  BOOL vertical = self.isVertical;
  UILayoutConstraintAxis axis = vertical ? UILayoutConstraintAxisVertical : UILayoutConstraintAxisHorizontal;
  if (_buttons.axis != axis) {
    _buttons.axis = axis;
  }
  CGRect bounds = self.bounds;
  CGFloat extent = MIN(vertical ? CGRectGetHeight(bounds) : CGRectGetWidth(bounds),
      _buttons.arrangedSubviews.count * 44.0);
  CGFloat thickness = MIN(vertical ? CGRectGetWidth(bounds) : CGRectGetHeight(bounds), 44);
  CGFloat width = vertical ? thickness : extent;
  CGFloat height = vertical ? extent : thickness;
  _buttons.frame = CGRectMake(CGRectGetMidX(bounds) - width / 2,
      CGRectGetMidY(bounds) - height / 2, width, height);
  CGFloat inset = thickness / 8;
  _background.frame = CGRectInset(_buttons.frame, vertical ? inset : 0, vertical ? 0 : inset);
  _background.layer.cornerRadius = (thickness - 2 * inset) / 2;
}

- (void)updatePageCount:(NSInteger)count currentPage:(NSInteger)currentPage
{
  if (_buttons.arrangedSubviews.count != count) {
    for (UIView *button in _buttons.arrangedSubviews) {
      [button removeFromSuperview];
    }
    for (NSInteger index = 0; index < count; index++) {
      UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
      button.tag = index;
      button.accessibilityLabel = [NSString localizedStringWithFormat:
          NSLocalizedString(@"Page %ld of %ld", @"Page control dot"), (long)(index + 1), (long)count];
      [self applyIndicatorImageToButton:button];
      [button addTarget:self action:@selector(pageSelected:) forControlEvents:UIControlEventTouchUpInside];
      [_buttons addArrangedSubview:button];
    }
    _background.hidden = count == 0;
    [self setNeedsLayout];
  }

  _currentPage = currentPage;
  [self updateButtonSelection];
}

- (void)updateButtonSelection
{
  UIColor *selectedColor = self.currentPageIndicatorColor ?: UIColor.labelColor;
  UIColor *unselectedColor = self.pageIndicatorColor ?: UIColor.tertiaryLabelColor;
  for (UIButton *button in _buttons.arrangedSubviews) {
    BOOL selected = button.tag == _currentPage;
    button.tintColor = selected ? selectedColor : unselectedColor;
    button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
  }
}

- (void)applyIndicatorImageToButton:(UIButton *)button
{
  UIImage *image = [self indicatorImageForPage:button.tag] ?: self.preferredIndicatorImage ?: _defaultDot;
  [button setImage:[image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] forState:UIControlStateNormal];
}

- (void)applyIndicatorStyle
{
  _background.effect = self.pagingControlColor == nil ? _defaultBackgroundEffect : nil;
  _background.backgroundColor = self.pagingControlColor;
  for (UIButton *button in _buttons.arrangedSubviews) {
    [self applyIndicatorImageToButton:button];
  }
  [self updateButtonSelection];
}

- (void)indicatorImageDidChangeForPage:(NSInteger)page
{
  NSArray<UIView *> *buttons = _buttons.arrangedSubviews;
  if (page < (NSInteger)buttons.count) {
    [self applyIndicatorImageToButton:(UIButton *)buttons[page]];
  }
}

- (void)pageSelected:(UIButton *)sender
{
  [self selectPage:sender.tag animated:YES];
}

@end

@implementation TiInfinitepagerNativePagingControl {
  UIPageControl *_control;
}

- (void)initializeState
{
  [super initializeState];
  _control = [[UIPageControl alloc] initWithFrame:CGRectZero];
  _control.backgroundStyle = UIPageControlBackgroundStyleProminent;
  _control.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
  _control.allowsContinuousInteraction = YES;
  _control.hidden = YES;
  [_control addTarget:self action:@selector(pageChanged:) forControlEvents:UIControlEventValueChanged];
  [self addSubview:_control];
}

- (void)setPagingControlBackgroundStyle_:(id)value
{
  UIPageControlBackgroundStyle style = UIPageControlBackgroundStyleProminent;
  if ([@"minimal" isEqual:value]) {
    style = UIPageControlBackgroundStyleMinimal;
  } else if ([@"automatic" isEqual:value]) {
    style = UIPageControlBackgroundStyleAutomatic;
  }
  _control.backgroundStyle = style;
}

- (void)layoutSubviews
{
  [super layoutSubviews];
  UIPageControlDirection direction = self.isVertical ? UIPageControlDirectionTopToBottom : UIPageControlDirectionLeftToRight;
  if (_control.direction != direction) {
    _control.direction = direction;
  }
  _control.frame = self.bounds;
}

- (void)updatePageCount:(NSInteger)count currentPage:(NSInteger)currentPage
{
  [self updatePageCount:count forPageControl:_control];
  if (_control.currentPage != currentPage) {
    _control.currentPage = currentPage;
  }
  _control.hidden = count == 0;
  _control.enabled = count > 1;
}

- (void)applyIndicatorStyle
{
  [self applyStyleToPageControl:_control];
}

- (void)indicatorImageDidChangeForPage:(NSInteger)page
{
  [self updateIndicatorImageForPage:page inPageControl:_control];
}

- (void)pageChanged:(UIPageControl *)sender
{
  BOOL scrubbing = sender.interactionState == UIPageControlInteractionStateContinuous;
  [self selectPage:sender.currentPage animated:!scrubbing];
}

@end
