#import "TiInfinitepagerViewProxy.h"
#import "TiBase.h"
#import "TiColor.h"
#import "TiUtils.h"
#import <math.h>

static const NSInteger MinimumCacheSize = 3;

@interface TiInfinitepagerView : TiInfinitepagerIndicatorView <UIScrollViewDelegate>
- (UIView *)containerForPage:(TiViewProxy *)page;
- (void)selectPage:(id)target animated:(BOOL)animated;
- (void)moveBy:(NSInteger)direction animated:(BOOL)animated;
- (void)cancelPaging;
- (void)layoutPageContents;
@end

@implementation TiInfinitepagerIndicatorProxy {
  NSMutableDictionary<NSNumber *, UIImage *> *_indicatorImages;
}

- (void)setIndicatorImageForPage:(id)args
{
  ENSURE_ARRAY(args);
  ENSURE_ARG_COUNT(args, 2);
  ENSURE_TYPE(args[1], NSNumber);
  double index = [args[1] doubleValue];
  if (!isfinite(index) || index < 0 || index >= (double)NSIntegerMax || trunc(index) != index) {
    return;
  }
  NSInteger page = (NSInteger)index;
  id value = args[0];
  TiThreadPerformOnMainThread(^{
    UIImage *image = value == NSNull.null ? nil : [TiUtils toImage:value proxy:self];
    if (image == nil && value != NSNull.null) {
      return;
    }
    if (_indicatorImages == nil && image != nil) {
      _indicatorImages = [NSMutableDictionary dictionary];
    }
    _indicatorImages[@(page)] = image;
    if ([self viewAttached]) {
      [(TiInfinitepagerIndicatorView *)self.view indicatorImageDidChangeForPage:page];
    }
  }, YES);
}

- (UIImage *)indicatorImageForPage:(NSInteger)page
{
  return _indicatorImages[@(page)];
}

@end

@implementation TiInfinitepagerIndicatorView

- (void)setPagingControlColor_:(id)value
{
  _pagingControlColor = value == NSNull.null ? nil : [[TiUtils colorValue:value] _color];
  [self applyIndicatorStyle];
}

- (void)setPageIndicatorColor_:(id)value
{
  _pageIndicatorColor = value == NSNull.null ? nil : [[TiUtils colorValue:value] _color];
  [self applyIndicatorStyle];
}

- (void)setCurrentPageIndicatorColor_:(id)value
{
  _currentPageIndicatorColor = value == NSNull.null ? nil : [[TiUtils colorValue:value] _color];
  [self applyIndicatorStyle];
}

- (void)setPreferredIndicatorImage_:(id)value
{
  _preferredIndicatorImage = value == NSNull.null ? nil : [TiUtils toImage:value proxy:self.proxy];
  [self applyIndicatorStyle];
}

- (void)applyIndicatorStyle
{
}

- (void)indicatorImageDidChangeForPage:(NSInteger)page
{
}

- (UIImage *)indicatorImageForPage:(NSInteger)page
{
  return [(TiInfinitepagerIndicatorProxy *)self.proxy indicatorImageForPage:page];
}

- (void)applyStyleToPageControl:(UIPageControl *)control
{
  control.backgroundColor = self.pagingControlColor;
  control.pageIndicatorTintColor = self.pageIndicatorColor;
  control.currentPageIndicatorTintColor = self.currentPageIndicatorColor;
  control.preferredIndicatorImage = self.preferredIndicatorImage;
}

- (void)updatePageCount:(NSInteger)count forPageControl:(UIPageControl *)control
{
  NSInteger previousCount = control.numberOfPages;
  if (previousCount == count) {
    return;
  }
  control.numberOfPages = count;
  for (NSInteger page = 0; page < count; page++) {
    [self updateIndicatorImageForPage:page inPageControl:control];
  }
}

- (void)updateIndicatorImageForPage:(NSInteger)page inPageControl:(UIPageControl *)control
{
  if (page < control.numberOfPages) {
    UIImage *image = [self indicatorImageForPage:page];
    if ([control indicatorImageForPage:page] != image) {
      [control setIndicatorImage:image forPage:page];
    }
  }
}

@end

@interface TiInfinitepagerViewProxy ()
@property (nonatomic, copy) NSArray<TiViewProxy *> *hostedPages;
- (void)syncPagingControls;
- (void)refreshPagingControl:(id<TiInfinitepagerPagingControlObserver>)control;
@end

@implementation TiInfinitepagerViewProxy {
  NSHashTable<id<TiInfinitepagerPagingControlObserver>> *_pagingControls;
}

- (void)_initWithProperties:(NSDictionary *)properties
{
  [self initializeProperty:@"views" defaultValue:@[]];
  [self initializeProperty:@"currentPage" defaultValue:@0];
  [self initializeProperty:@"infinite" defaultValue:@YES];
  [self initializeProperty:@"pagingDirection" defaultValue:@"horizontal"];
  [self initializeProperty:@"cacheSize" defaultValue:@(MinimumCacheSize)];
  [self initializeProperty:@"showPagingControl" defaultValue:@NO];
  [self initializeProperty:@"scrollingEnabled" defaultValue:@YES];
  [self initializeProperty:@"disableBounce" defaultValue:@NO];
  [self initializeProperty:@"clipViews" defaultValue:@YES];
  [super _initWithProperties:properties];
}

- (TiUIView *)newView
{
  return [[TiInfinitepagerView alloc] initWithFrame:CGRectZero];
}

- (UIView *)parentViewForChild:(TiViewProxy *)child
{
  if ([self viewAttached]) {
    UIView *container = [(TiInfinitepagerView *)self.view containerForPage:child];
    if (container != nil) {
      return container;
    }
  }
  return [super parentViewForChild:child];
}

- (void)childWillResize:(TiViewProxy *)child
{
  if (_hostedPages == nil || [_hostedPages indexOfObjectIdenticalTo:child] == NSNotFound) {
    [super childWillResize:child];
  }
}

- (void)scrollToView:(id)args
{
  if (![args isKindOfClass:NSArray.class] || [args count] == 0) {
    return;
  }
  id target = args[0];
  BOOL animated = [args count] < 2 || [TiUtils boolValue:args[1] def:YES];
  TiThreadPerformOnMainThread(^{
    [(TiInfinitepagerView *)self.view selectPage:target animated:animated];
  }, YES);
}

- (void)moveNext:(id)args
{
  [self moveBy:1 arguments:args];
}

- (void)movePrevious:(id)args
{
  [self moveBy:-1 arguments:args];
}

- (void)moveBy:(NSInteger)direction arguments:(id)args
{
  BOOL animated = ![args isKindOfClass:NSArray.class] || [args count] == 0 ||
      [TiUtils boolValue:[args firstObject] def:YES];
  TiThreadPerformOnMainThread(^{
    [(TiInfinitepagerView *)self.view moveBy:direction animated:animated];
  }, YES);
}

- (void)_attachPagingControl:(id<TiInfinitepagerPagingControlObserver>)control
{
  if (_pagingControls == nil) {
    _pagingControls = [NSHashTable weakObjectsHashTable];
  }
  [_pagingControls addObject:control];
  [self refreshPagingControl:control];
}

- (void)_detachPagingControl:(id<TiInfinitepagerPagingControlObserver>)control
{
  [_pagingControls removeObject:control];
}

- (void)refreshPagingControl:(id<TiInfinitepagerPagingControlObserver>)control
{
  id views = [self valueForUndefinedKey:@"views"];
  NSInteger count = [views isKindOfClass:NSArray.class] ? [views count] : 0;
  NSInteger current = [TiUtils intValue:[self valueForUndefinedKey:@"currentPage"] def:0];
  [control updatePageCount:count currentPage:MAX(0, MIN(current, count - 1))];
}

- (void)syncPagingControls
{
  for (id<TiInfinitepagerPagingControlObserver> control in _pagingControls) {
    [self refreshPagingControl:control];
  }
}

- (void)windowWillOpen
{
  [super windowWillOpen];
  for (TiViewProxy *page in _hostedPages) {
    [page windowWillOpen];
  }
}

- (void)windowDidOpen
{
  [super windowDidOpen];
  for (TiViewProxy *page in _hostedPages) {
    [page windowDidOpen];
  }
  if ([self viewAttached]) {
    // UIKit may have sized the pager before Titanium opened the hosted pages.
    TiInfinitepagerView *pager = (TiInfinitepagerView *)self.view;
    [pager layoutIfNeeded];
    [pager layoutPageContents];
  }
}

- (void)windowWillClose
{
  if ([self viewAttached]) {
    [(TiInfinitepagerView *)self.view cancelPaging];
  }
  for (TiViewProxy *page in _hostedPages) {
    [page windowWillClose];
  }
  [super windowWillClose];
}

- (void)windowDidClose
{
  for (TiViewProxy *page in _hostedPages) {
    [page windowDidClose];
  }
  [super windowDidClose];
}

- (void)parentWillShow
{
  [super parentWillShow];
  for (TiViewProxy *page in _hostedPages) {
    [page parentWillShow];
  }
}

- (void)parentWillHide
{
  for (TiViewProxy *page in _hostedPages) {
    [page parentWillHide];
  }
  [super parentWillHide];
}

- (void)dealloc
{
  for (TiViewProxy *page in _hostedPages) {
    if (page.parent == self) {
      page.parent = nil;
    }
  }
}

@end

@implementation TiInfinitepagerView {
  UIScrollView *_scrollView;
  UIPageControl *_dots;
  NSMapTable<TiViewProxy *, UIView *> *_containers;
  NSArray<TiViewProxy *> *_pages;
  NSSet<TiViewProxy *> *_positionedPages;
  CGSize _pageSize;
  CGRect _hitRect;
  NSInteger _currentPage;
  NSInteger _requestedPage;
  NSInteger _currentSlot;
  NSInteger _slotCount;
  NSInteger _firstLoopPage;
  NSInteger _finiteCacheStart;
  NSInteger _cacheSize;
  BOOL _infinite;
  BOOL _vertical;
  BOOL _showsDots;
  BOOL _scrollingEnabled;
  BOOL _disableBounce;
  BOOL _clipViews;
  BOOL _configured;
  BOOL _positioning;
  BOOL _animatingToPage;
  BOOL _scrollInProgress;
}

- (void)initializeState
{
  [super initializeState];
  _infinite = YES;
  _hitRect = CGRectNull;
  _scrollingEnabled = YES;
  _clipViews = YES;
  _cacheSize = MinimumCacheSize;
  _pages = @[];
  _containers = [NSMapTable strongToStrongObjectsMapTable];

  _scrollView = [[UIScrollView alloc] initWithFrame:CGRectZero];
  _scrollView.pagingEnabled = YES;
  _scrollView.bounces = NO;
  _scrollView.showsHorizontalScrollIndicator = NO;
  _scrollView.showsVerticalScrollIndicator = NO;
  _scrollView.scrollsToTop = NO;
  _scrollView.directionalLockEnabled = YES;
  _scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
  _scrollView.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
  _scrollView.delegate = self;
  [self addSubview:_scrollView];

  _dots = [[UIPageControl alloc] initWithFrame:CGRectZero];
  _dots.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;
  _dots.allowsContinuousInteraction = NO;
  _dots.backgroundStyle = UIPageControlBackgroundStyleProminent;
  _dots.hidden = YES;
  [_dots addTarget:self action:@selector(dotsChanged:) forControlEvents:UIControlEventValueChanged];
  [self addSubview:_dots];
  [self updateClipping];
}

- (void)configurationSet
{
  [super configurationSet];
  _currentPage = [self clampedPage:_requestedPage];
  _configured = YES;
  [self updatePagePositions];
  [self syncCurrentPage];
}

- (UIView *)containerForPage:(TiViewProxy *)page
{
  return [_containers objectForKey:page];
}

- (NSInteger)clampedPage:(NSInteger)index
{
  return MIN(MAX(0, index), MAX(0, (NSInteger)_pages.count - 1));
}

- (NSInteger)neighbor:(NSInteger)direction
{
  NSInteger count = _pages.count;
  if (count < 2) {
    return NSNotFound;
  }
  NSInteger index = _currentPage + direction;
  if (_infinite) {
    return (index + count) % count;
  }
  return index >= 0 && index < count ? index : NSNotFound;
}

- (CGFloat)pageLength
{
  return _vertical ? _pageSize.height : _pageSize.width;
}

- (CGPoint)offsetForSlot:(NSInteger)slot
{
  CGFloat distance = slot * [self pageLength];
  return _vertical ? CGPointMake(0, distance) : CGPointMake(distance, 0);
}

- (CGFloat)pagingOffset
{
  CGPoint offset = _scrollView.contentOffset;
  return _vertical ? offset.y : offset.x;
}

- (void)placePage:(NSInteger)index inSlot:(NSInteger)slot
{
  if (index == NSNotFound || index >= (NSInteger)_pages.count) {
    return;
  }
  UIView *container = [self containerForPage:_pages[index]];
  CGRect frame = (CGRect){ [self offsetForSlot:slot], _pageSize };
  if (!CGRectEqualToRect(container.frame, frame)) {
    container.frame = frame;
  }
  if (container.hidden) {
    container.hidden = NO;
    [container layoutIfNeeded];
  }
}

- (NSInteger)cachedPageCount
{
  return MIN(_cacheSize, (NSInteger)_pages.count);
}

- (NSInteger)pageAtSlot:(NSInteger)slot
{
  if (_infinite && _pages.count > 0) {
    return (_firstLoopPage + slot) % (NSInteger)_pages.count;
  }
  return slot;
}

- (void)positionCachedPagesFromSlot:(NSInteger)first count:(NSInteger)count
{
  NSMutableSet<TiViewProxy *> *positioned = [NSMutableSet setWithCapacity:count];
  for (NSInteger slot = first; slot < first + count; slot++) {
    NSInteger index = [self pageAtSlot:slot];
    [self placePage:index inSlot:slot];
    [positioned addObject:_pages[index]];
  }
  for (TiViewProxy *page in _positionedPages) {
    if (![positioned containsObject:page]) {
      [self containerForPage:page].hidden = YES;
    }
  }
  _positionedPages = positioned;
}

- (void)prepareFinitePagesNearSlot:(NSInteger)slot
{
  NSInteger count = [self cachedPageCount];
  NSInteger start = MIN(MAX(0, slot - MAX(0, count - 1) / 2), (NSInteger)_pages.count - count);
  if (start != _finiteCacheStart) {
    _finiteCacheStart = start;
    [self positionCachedPagesFromSlot:start count:count];
  }
}

- (void)updatePagePositions
{
  _positioning = YES;
  NSInteger count = _pages.count;
  NSInteger cached = [self cachedPageCount];
  if (_infinite && count > 1) {
    // Two pages need slots on both sides, but share the same live neighbor.
    _slotCount = count == 2 ? 3 : cached;
    _currentSlot = (_slotCount - 1) / 2;
    _firstLoopPage = (_currentPage + count - _currentSlot) % count;
    [self positionCachedPagesFromSlot:0 count:cached];
  } else {
    _slotCount = MAX(1, count);
    _currentSlot = _currentPage;
    _firstLoopPage = 0;
    _finiteCacheStart = NSNotFound;
    [self prepareFinitePagesNearSlot:_currentSlot];
  }
  CGPoint lastSlot = [self offsetForSlot:_slotCount - 1];
  _scrollView.contentSize = CGSizeMake(lastSlot.x + _pageSize.width, lastSlot.y + _pageSize.height);
  [_scrollView setContentOffset:[self offsetForSlot:_currentSlot] animated:NO];
  [self updateScrollingEnabled];
  _positioning = NO;
  [self updatePageIndicator];
}

- (void)updatePageIndicator
{
  [self updatePageCount:_pages.count forPageControl:_dots];
  _dots.currentPage = _currentPage;
  _dots.hidden = !_showsDots || _pages.count == 0;
}

- (void)applyIndicatorStyle
{
  [self applyStyleToPageControl:_dots];
}

- (void)indicatorImageDidChangeForPage:(NSInteger)page
{
  [self updateIndicatorImageForPage:page inPageControl:_dots];
}

- (void)updateScrollingEnabled
{
  _scrollView.scrollEnabled = _scrollingEnabled && _pages.count > 1;
}

- (void)setScrollingEnabled_:(id)value
{
  BOOL enabled = [TiUtils boolValue:value def:YES];
  if (_scrollingEnabled == enabled) {
    return;
  }
  _scrollingEnabled = enabled;
  if (!enabled && !_animatingToPage && (_scrollView.dragging || _scrollView.decelerating)) {
    [self cancelPaging];
  } else {
    [self updateScrollingEnabled];
  }
}

- (void)layoutSubviews
{
  [super layoutSubviews];

  _dots.frame = CGRectMake(0, MAX(0, self.bounds.size.height - self.safeAreaInsets.bottom - 44),
      self.bounds.size.width, 44);
  if (!CGSizeEqualToSize(_pageSize, self.bounds.size)) {
    [self cancelPaging];
    _pageSize = self.bounds.size;
    _scrollView.frame = self.bounds;
    [self updatePagePositions];
    [self layoutPageContents];
  }
}

- (void)safeAreaInsetsDidChange
{
  [super safeAreaInsetsDidChange];
  [self setNeedsLayout];
}

- (void)layoutPageContents
{
  CGRect viewport = (CGRect){ CGPointZero, _pageSize };
  if (CGRectIsEmpty(viewport)) {
    return;
  }
  for (TiViewProxy *page in _pages) {
    UIView *container = [self containerForPage:page];
    container.bounds = viewport;
    if (!CGRectEqualToRect(page.sandboxBounds, viewport)) {
      page.sandboxBounds = viewport;
      [page parentSizeWillChange];
      [page refreshSize];
      [page refreshPosition];
    }
    [page layoutChildrenIfNeeded];
  }
}

- (void)setViews_:(id)value
{
  TiInfinitepagerViewProxy *owner = (TiInfinitepagerViewProxy *)self.proxy;
  if (![value isKindOfClass:NSArray.class]) {
    [self rejectViews];
    return;
  }
  NSArray *newPages = [value copy];
  NSHashTable *seen = [NSHashTable hashTableWithOptions:NSPointerFunctionsObjectPointerPersonality];
  for (id item in newPages) {
    if (![item isKindOfClass:TiViewProxy.class] || item == owner ||
        [item isKindOfClass:NSClassFromString(@"TiWindowProxy")] || [seen containsObject:item]) {
      [self rejectViews];
      return;
    }
    TiViewProxy *page = item;
    if (page.parent != nil && page.parent != owner) {
      [self rejectViews];
      return;
    }
    for (TiViewProxy *ancestor = owner.parent; ancestor != nil; ancestor = ancestor.parent) {
      if (page == ancestor) {
        [self rejectViews];
        return;
      }
    }
    [seen addObject:page];
  }

  [self cancelPaging];
  TiViewProxy *oldSelection = _pages.count > 0 ? _pages[_currentPage] : nil;
  NSInteger oldIndex = _currentPage;
  for (TiViewProxy *page in owner.hostedPages) {
    if (![seen containsObject:page]) {
      if ([page windowHasOpened]) {
        [page windowWillClose];
        [page windowDidClose];
      }
      [[self containerForPage:page] removeFromSuperview];
      [_containers removeObjectForKey:page];
      page.parent = nil;
      [page detachView];
      [owner forgetProxy:page];
    }
  }

  owner.hostedPages = newPages;
  _pages = newPages;
  NSUInteger retainedIndex = oldSelection != nil ? [_pages indexOfObjectIdenticalTo:oldSelection] : NSNotFound;
  _currentPage = retainedIndex == NSNotFound
      ? [self clampedPage:(_configured ? oldIndex : _requestedPage)]
      : (NSInteger)retainedIndex;

  for (TiViewProxy *page in _pages) {
    if ([self containerForPage:page] != nil) {
      continue;
    }
    if (page.parent != owner) {
      [owner rememberProxy:page];
    }
    UIView *container = [[UIView alloc] initWithFrame:(CGRect){ CGPointZero, _pageSize }];
    container.hidden = YES;
    container.clipsToBounds = _scrollView.clipsToBounds;
    [_containers setObject:container forKey:page];
    [_scrollView addSubview:container];
    page.sandboxBounds = container.bounds;
    page.parent = owner;
    [container addSubview:page.view];
    if ([owner windowHasOpened] && [self window] != nil) {
      [page windowDidOpen];
    }
  }
  [owner replaceValue:_pages forKey:@"views" notification:NO];
  [self updatePagePositions];
  [self layoutPageContents];
  if (_configured) {
    [self syncCurrentPage];
    if (oldIndex != _currentPage || (oldSelection != nil && oldSelection != [self selectedView])) {
      [self fireChangeFrom:oldIndex];
    }
  }
}

- (void)rejectViews
{
  NSLog(@"[TiInfinitePager] views must contain unique, unparented Titanium views");
  [self.proxy replaceValue:_pages forKey:@"views" notification:NO];
}

- (void)setInfinite_:(id)value
{
  BOOL enabled = [TiUtils boolValue:value def:YES];
  if (enabled != _infinite) {
    [self cancelPaging];
    _infinite = enabled;
    [self updateBounce];
    [self updatePagePositions];
  }
}

- (void)setPagingDirection_:(id)value
{
  BOOL vertical = [@"vertical" isEqual:value];
  if (!vertical && ![@"horizontal" isEqual:value]) {
    [self.proxy replaceValue:(_vertical ? @"vertical" : @"horizontal") forKey:@"pagingDirection" notification:NO];
    return;
  }
  if (vertical != _vertical) {
    [self cancelPaging];
    _vertical = vertical;
    [self updatePagePositions];
  }
}

- (void)setCacheSize_:(id)value
{
  double size = [value isKindOfClass:NSNumber.class] ? [value doubleValue] : NAN;
  if (!isfinite(size) || size < 0 || floor(size) != size) {
    [self.proxy replaceValue:@(_cacheSize) forKey:@"cacheSize" notification:NO];
    return;
  }
  NSInteger requested = size >= (double)NSIntegerMax ? NSIntegerMax : (NSInteger)size;
  NSInteger effective = MAX(MinimumCacheSize, requested);
  [self.proxy replaceValue:@(effective) forKey:@"cacheSize" notification:NO];
  if (effective == _cacheSize) {
    return;
  }
  if (MIN(effective, (NSInteger)_pages.count) == [self cachedPageCount]) {
    _cacheSize = effective;
    return;
  }
  [self cancelPaging];
  _cacheSize = effective;
  [self updatePagePositions];
}

- (void)setDisableBounce_:(id)value
{
  _disableBounce = [TiUtils boolValue:value def:NO];
  [self updateBounce];
}

- (void)updateBounce
{
  // In loop mode the scroll view's ends are temporary page slots.
  _scrollView.bounces = !_infinite && !_disableBounce;
}

- (void)setHitRect_:(id)value
{
  CGRect rect = [TiUtils rectValue:value];
  if (!isfinite(rect.origin.x) || !isfinite(rect.origin.y) ||
      !isfinite(rect.size.width) || !isfinite(rect.size.height) ||
      rect.size.width <= 0 || rect.size.height <= 0) {
    _hitRect = CGRectNull;
    return;
  }
  _hitRect = rect;
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event
{
  if (CGRectIsNull(_hitRect)) {
    return [super hitTest:point withEvent:event];
  }
  if (!CGRectContainsPoint(_hitRect, point)) {
    return nil;
  }
  if (CGRectContainsPoint(self.bounds, point)) {
    return [super hitTest:point withEvent:event];
  }
  if (self.hidden || self.alpha < 0.01 || !self.userInteractionEnabled ||
      ![self interactionEnabled] || !_scrollView.scrollEnabled) {
    return nil;
  }

  // Route the extended area to the pan recognizer without tapping a neighboring page.
  return _scrollView;
}

- (void)setClipViews_:(id)value
{
  _clipViews = [TiUtils boolValue:value def:YES];
  [self updateClipping];
}

- (void)updateClipping
{
  // A Titanium clipMode override applies to the entire native pager hierarchy.
  int mode = [TiUtils intValue:[self.proxy valueForUndefinedKey:@"clipMode"] def:0];
  BOOL clips = mode == 0 ? _clipViews : mode > 0;
  self.clipsToBounds = clips;
  _scrollView.clipsToBounds = clips;
  for (TiViewProxy *page in _pages) {
    [self containerForPage:page].clipsToBounds = clips;
  }
}

- (void)setShowPagingControl_:(id)value
{
  _showsDots = [TiUtils boolValue:value def:NO];
  _dots.hidden = !_showsDots || _pages.count == 0;
}

- (NSInteger)indexForTarget:(id)target
{
  if ([target isKindOfClass:NSNumber.class]) {
    NSInteger index = [target integerValue];
    return index >= 0 && [target doubleValue] == (double)index ? index : NSNotFound;
  }
  return [_pages indexOfObjectIdenticalTo:target];
}

- (void)setCurrentPage_:(id)value
{
  if (!_configured) {
    NSInteger index = [self indexForTarget:value];
    if (index != NSNotFound) {
      _requestedPage = index;
    }
    return;
  }
  [self selectPage:value animated:NO];
  [self syncCurrentPage];
}

- (void)selectPage:(id)target animated:(BOOL)animated
{
  [self selectPageAtIndex:[self indexForTarget:target] animated:animated direction:0];
}

- (void)moveBy:(NSInteger)direction animated:(BOOL)animated
{
  [self selectPageAtIndex:[self neighbor:direction] animated:animated direction:direction];
}

- (void)selectPageAtIndex:(NSInteger)index animated:(BOOL)animated direction:(NSInteger)direction
{
  if (index >= (NSInteger)_pages.count) {
    return;
  }
  CGPoint selectedOffset = [self offsetForSlot:_currentSlot];
  if (_animatingToPage || _scrollView.dragging || _scrollView.decelerating ||
      !CGPointEqualToPoint(_scrollView.contentOffset, selectedOffset)) {
    [self cancelPaging];
  }
  if (index == _currentPage) {
    return;
  }

  NSInteger previous = [self neighbor:-1];
  NSInteger next = [self neighbor:1];
  BOOL adjacent = index == previous || index == next;
  if (animated && adjacent && [self pageLength] > 0 && self.window != nil &&
      !UIAccessibilityIsReduceMotionEnabled()) {
    BOOL forward = index == next;
    if (index == previous && index == next) {
      // Relative moves specify which side of a two-page loop to use.
      forward = direction == 0 ? index > _currentPage : direction > 0;
    }
    NSInteger slot = _currentSlot + (forward ? 1 : -1);
    [self placePage:index inSlot:slot];
    _animatingToPage = YES;
    _scrollInProgress = YES;
    [_scrollView setContentOffset:[self offsetForSlot:slot] animated:YES];
    return;
  }
  NSInteger count = _pages.count;
  NSInteger slot = _infinite ? (index - _firstLoopPage + count) % count : index;
  [self commitPage:index atSlot:slot < _slotCount ? slot : NSNotFound scrollEnded:NO];
}

- (void)cancelPaging
{
  _animatingToPage = NO;
  _scrollInProgress = NO;
  _positioning = YES;
  _scrollView.scrollEnabled = NO;
  [_scrollView setContentOffset:[self offsetForSlot:_currentSlot] animated:NO];
  if (!_infinite) {
    [self prepareFinitePagesNearSlot:_currentSlot];
  }
  [self updateScrollingEnabled];
  _positioning = NO;
}

- (TiViewProxy *)selectedView
{
  return _pages.count > 0 ? _pages[_currentPage] : nil;
}

- (void)syncCurrentPage
{
  TiInfinitepagerViewProxy *owner = (TiInfinitepagerViewProxy *)self.proxy;
  [owner replaceValue:@(_currentPage) forKey:@"currentPage" notification:NO];
  [owner syncPagingControls];
}

- (void)fireChangeFrom:(NSInteger)previous
{
  if ([self.proxy _hasListeners:@"change"]) {
    [self.proxy fireEvent:@"change" withObject:@{
      @"currentPage" : @(_currentPage),
      @"previousPage" : @(previous),
      @"view" : (id)[self selectedView] ?: NSNull.null
    } propagate:NO];
  }
}

- (void)commitPage:(NSInteger)index atSlot:(NSInteger)slot scrollEnded:(BOOL)scrollEnded
{
  NSInteger previous = _currentPage;
  _currentPage = index;
  if (slot == NSNotFound || (_infinite && (slot == 0 || slot == _slotCount - 1))) {
    [self updatePagePositions];
  } else {
    _currentSlot = slot;
    [_scrollView setContentOffset:[self offsetForSlot:slot] animated:NO];
    [self updatePageIndicator];
  }
  [self syncCurrentPage];
  NSDictionary *endEvent = nil;
  if (scrollEnded && [self.proxy _hasListeners:@"scrollend"]) {
    endEvent = @{ @"currentPage" : @(index), @"view" : (id)[self selectedView] ?: NSNull.null };
  }
  if (_currentPage != previous) {
    [self fireChangeFrom:previous];
  }
  if (endEvent != nil) {
    [self.proxy fireEvent:@"scrollend" withObject:endEvent propagate:NO];
  }
}

- (void)dotsChanged:(UIPageControl *)sender
{
  [self selectPage:@(sender.currentPage) animated:YES];
  // Keep the indicator on the committed page until the animation finishes.
  sender.currentPage = _currentPage;
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView
{
  _animatingToPage = NO;
  _scrollInProgress = YES;
}

- (NSInteger)nearestSlotToPosition:(CGFloat)position
{
  return MIN(MAX(0, lround(position)), _slotCount - 1);
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView
{
  CGFloat length = [self pageLength];
  if (_positioning || length <= 0 || _pages.count < 2) {
    return;
  }
  CGFloat position = [self pagingOffset] / length;
  NSInteger slot = [self nearestSlotToPosition:position];
  if (!_infinite) {
    [self prepareFinitePagesNearSlot:slot];
  } else if (!_animatingToPage && _pages.count == 2 && position != _currentSlot) {
    // The two-page loop switches its shared neighbor at the center.
    [self placePage:1 - _currentPage inSlot:_currentSlot + (position > _currentSlot ? 1 : -1)];
  }

  if (_scrollInProgress && [self.proxy _hasListeners:@"scroll"]) {
    NSInteger index = [self pageAtSlot:slot];
    // Report movement relative to the settled page across the wrap boundary.
    CGFloat pageAsFloat = _infinite ? _currentPage + position - _currentSlot : position;
    [self.proxy fireEvent:@"scroll" withObject:@{
      @"currentPage" : @(index),
      @"currentPageAsFloat" : @(pageAsFloat),
      @"view" : _pages[index]
    } propagate:NO];
  }
}

- (void)settleScroll
{
  CGFloat length = [self pageLength];
  if (_positioning || length <= 0 || _pages.count == 0) {
    return;
  }
  BOOL scrollEnded = _scrollInProgress;
  _scrollInProgress = NO;
  _animatingToPage = NO;
  NSInteger slot = [self nearestSlotToPosition:[self pagingOffset] / length];
  [self commitPage:[self pageAtSlot:slot] atSlot:slot scrollEnded:scrollEnded];
}

- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate
{
  if (!decelerate) {
    [self settleScroll];
  }
}

- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView
{
  if (!_animatingToPage && !scrollView.dragging) {
    [self settleScroll];
  }
}

- (void)scrollViewDidEndScrollingAnimation:(UIScrollView *)scrollView
{
  if (_animatingToPage) {
    [self settleScroll];
  }
}

@end
