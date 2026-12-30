#import "TiViewProxy.h"
#import "TiUIView.h"

@protocol TiInfinitepagerPagingControlObserver <NSObject>
- (void)updatePageCount:(NSInteger)count currentPage:(NSInteger)currentPage;
@end

@interface TiInfinitepagerIndicatorProxy : TiViewProxy
- (void)setIndicatorImageForPage:(id)args;
- (UIImage *)indicatorImageForPage:(NSInteger)page;
@end

@interface TiInfinitepagerIndicatorView : TiUIView
@property (nonatomic, readonly) UIColor *pagingControlColor;
@property (nonatomic, readonly) UIColor *pageIndicatorColor;
@property (nonatomic, readonly) UIColor *currentPageIndicatorColor;
@property (nonatomic, readonly) UIImage *preferredIndicatorImage;
- (void)applyIndicatorStyle;
- (void)indicatorImageDidChangeForPage:(NSInteger)page;
- (UIImage *)indicatorImageForPage:(NSInteger)page;
- (void)applyStyleToPageControl:(UIPageControl *)control;
- (void)updatePageCount:(NSInteger)count forPageControl:(UIPageControl *)control;
- (void)updateIndicatorImageForPage:(NSInteger)page inPageControl:(UIPageControl *)control;
@end

@interface TiInfinitepagerViewProxy : TiInfinitepagerIndicatorProxy
- (void)scrollToView:(id)args;
- (void)moveNext:(id)args;
- (void)movePrevious:(id)args;
- (void)_attachPagingControl:(id<TiInfinitepagerPagingControlObserver>)control;
- (void)_detachPagingControl:(id<TiInfinitepagerPagingControlObserver>)control;
@end
