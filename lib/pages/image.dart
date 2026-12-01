import 'package:intaroado/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:cached_network_image/cached_network_image.dart'; // 可选

class ImagePage extends StatefulWidget {
  const ImagePage({super.key});

  @override
  State<ImagePage> createState() => _ImagePageState();
}

class _ImagePageState extends State<ImagePage> {
  // 示例图片列表（可以是本地或网络图片）
  final List<String> imageUrls = [
    'https://cdn-www.huorong.cn/Public/Uploads/uploadfile/images/20250729/qiyebanwebduanbeijing.png', // 网络图片示例
    'assets/logo.jpg', // 本地图片示例
    'https://cdn-www.huorong.cn/Public/Uploads/uploadfile/images/20250729/qiyebanwebduanbeijing.png', // 网络图片示例
    'assets/logo.jpg', // 本地图片示例
    'assets/card.jpeg', // 本地图片示例
    'https://getbootstrap.com/docs/5.3/assets/img/favicons/android-chrome-192x192.png',
    'https://gw.alipayobjects.com/zos/antfincdn/nc7Fc0XBg5/8a6844f5-a6ed-4630-9177-4fa5d0b7dd47.png',
  ];

  int currentIndex = 0;

  // 图片查看器
  void _openGallery(int index) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => GalleryWidget(
          imageUrls: imageUrls,
          initialIndex: index,
          onPageChanged: (index) {
            setState(() {
              currentIndex = index;
            });
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppLocalizations.of(context).imageList,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          // 图片网格预览
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: imageUrls.length,
            itemBuilder: (context, index) {
              return GestureDetector(
                onTap: () => _openGallery(index),
                child: Hero(
                  tag: index,
                  child: imageUrls[index].startsWith('http')
                      ? CachedNetworkImage(
                          imageUrl: imageUrls[index],
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            color: Colors.grey[300],
                            child: const Icon(Icons.image),
                          ),
                          errorWidget: (context, url, error) =>
                              const Icon(Icons.error),
                        )
                      : Image.asset(imageUrls[index], fit: BoxFit.cover),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

// 独立的画廊组件，管理自己的状态
class GalleryWidget extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;
  final ValueChanged<int> onPageChanged;

  const GalleryWidget({
    super.key,
    required this.imageUrls,
    required this.initialIndex,
    required this.onPageChanged,
  });

  @override
  State<GalleryWidget> createState() => _GalleryWidgetState();
}

class _GalleryWidgetState extends State<GalleryWidget> {
  late PageController _pageController;
  late int currentIndex;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // 构建单个图片视图 - 现在这个方法在_GalleryWidgetState类中
  PhotoViewGalleryPageOptions _buildItem(BuildContext context, int index) {
    return PhotoViewGalleryPageOptions(
      imageProvider: widget.imageUrls[index].startsWith('http')
          ? CachedNetworkImageProvider(widget.imageUrls[index]) // 网络图片
          : AssetImage(widget.imageUrls[index]) as ImageProvider, // 本地图片
      initialScale: PhotoViewComputedScale.contained,
      minScale: PhotoViewComputedScale.contained * 0.8,
      maxScale: PhotoViewComputedScale.covered * 2,
      heroAttributes: PhotoViewHeroAttributes(tag: index),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PhotoViewGallery.builder(
              scrollPhysics: const BouncingScrollPhysics(),
              builder: _buildItem, // 这里使用当前类中的_buildItem方法
              itemCount: widget.imageUrls.length,
              backgroundDecoration: const BoxDecoration(color: Colors.black),
              pageController: _pageController,
              onPageChanged: (index) {
                setState(() {
                  currentIndex = index;
                });
                widget.onPageChanged(index);
              },
            ),
            // 顶部关闭按钮
            SafeArea(
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: IconButton(
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
              ),
            ),
            // 底部指示器
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${currentIndex + 1} / ${widget.imageUrls.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
