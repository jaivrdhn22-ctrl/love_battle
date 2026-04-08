import 'package:flutter/material.dart';
import 'package:love_battle/core/navigation/app_navigator.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import '../../../shared/widgets/amor_loader.dart';

class PhotoViewerArgs {
  const PhotoViewerArgs({
    required this.photos,
    required this.initialIndex,
    this.profileId,
  });

  final List<String> photos;
  final int initialIndex;
  final String? profileId; // Optional: used for hero tag matching
}

class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({super.key, required this.args});

  final PhotoViewerArgs args;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;
  double _dragStartY = 0.0;
  double _dragStartX = 0.0;
  double _verticalDragOffset = 0.0;
  bool _isVerticalDrag = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.args.initialIndex.clamp(0, widget.args.photos.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  void _onPanStart(DragStartDetails details) {
    _dragStartY = details.globalPosition.dy;
    _dragStartX = details.globalPosition.dx;
    _isVerticalDrag = false;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    final deltaY = details.globalPosition.dy - _dragStartY;
    final deltaX = details.globalPosition.dx - _dragStartX;
    final absDeltaY = deltaY.abs();
    final absDeltaX = deltaX.abs();

    // Only activate vertical drag if movement is primarily vertical
    if (!_isVerticalDrag && absDeltaY > 10) {
      _isVerticalDrag = absDeltaY > absDeltaX * 1.5;
    }

    if (_isVerticalDrag && deltaY > 0) {
      // Only allow downward drags
      setState(() {
        _verticalDragOffset = deltaY;
      });
    }
  }

  void _onPanEnd(DragEndDetails details) {
    // Close if dragged down more than 100 pixels
    if (_isVerticalDrag && _verticalDragOffset > 100) {
      AppNavigator.pop(context);
    } else {
      setState(() {
        _verticalDragOffset = 0.0;
        _isVerticalDrag = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.args.photos.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => AppNavigator.pop(context),
          ),
        ),
        body: const Center(
          child: Text(
            'No photos available',
            style: TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        child: Transform.translate(
          offset: Offset(0, _verticalDragOffset),
          child: Opacity(
            opacity: _verticalDragOffset > 0
                ? (1.0 - (_verticalDragOffset / 300).clamp(0.0, 0.5))
                : 1.0,
            child: Stack(
              children: [
                // Photo viewer with PhotoViewGallery
                PhotoViewGallery.builder(
                  pageController: _pageController,
                  itemCount: widget.args.photos.length,
                  onPageChanged: _onPageChanged,
                  backgroundDecoration: const BoxDecoration(color: Colors.black),
                  scrollPhysics: const BouncingScrollPhysics(),
                  builder: (context, index) {
                    final heroTag = widget.args.profileId != null
                        ? 'profile-photo-full-${widget.args.profileId}-$index'
                        : 'photo-viewer-$index';
                    return PhotoViewGalleryPageOptions(
                      imageProvider: NetworkImage(widget.args.photos[index]),
                      heroAttributes: PhotoViewHeroAttributes(tag: heroTag),
                      minScale: PhotoViewComputedScale.contained,
                      maxScale: PhotoViewComputedScale.covered * 3.5,
                      initialScale: PhotoViewComputedScale.contained,
                    );
                  },
                  loadingBuilder: (context, event) => const Center(
                    child: AmorLoader(size: 32, color: Colors.white),
                  ),
                ),
          // Top bar with back button
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => AppNavigator.pop(context),
                    icon: Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white.withOpacity(0.9),
                      size: 24,
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black.withOpacity(0.35),
                      padding: const EdgeInsets.all(11),
                      shape: const CircleBorder(),
                    ),
                  ),
                  // Photo counter
                  if (widget.args.photos.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.35),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / ${widget.args.photos.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


