import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/photo_storage.dart';
import '../../widgets/custom_app_bar.dart';
import '../../widgets/ios_glass.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<String> photoPaths;
  final int initialIndex;

  const PhotoViewerScreen({
    super.key,
    required this.photoPaths,
    this.initialIndex = 0,
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final title = Text('${_currentIndex + 1} / ${widget.photoPaths.length}');
    final screen = Scaffold(
      backgroundColor: isIos ? Colors.black : null,
      appBar: isIos
          ? AppBar(
              title: title,
              centerTitle: true,
              backgroundColor: Colors.black,
              foregroundColor: Colors.white,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              leadingWidth: 60,
              leading: const Padding(
                padding: EdgeInsets.only(left: 16),
                child: Center(
                  child: GlassBackground(
                    child: SizedBox.square(
                      dimension: 44,
                      child: AppBackButton(),
                    ),
                  ),
                ),
              ),
            )
          : AppBar(title: title),
      body: PageView.builder(
        controller: _pageController,
        itemCount: widget.photoPaths.length,
        onPageChanged: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        itemBuilder: (context, index) {
          return Center(
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: StoredPhoto(widget.photoPaths[index], fit: BoxFit.contain),
            ),
          );
        },
      ),
    );
    // Фон всегда чёрный: стекло и значок берутся из тёмной темы.
    return isIos
        ? Theme(
            data: ThemeData(brightness: Brightness.dark),
            child: screen,
          )
        : screen;
  }
}
