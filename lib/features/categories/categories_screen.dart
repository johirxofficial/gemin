import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../shared/widgets/gemin_widgets.dart';
import '../../state/catalog_controller.dart';
import 'category_channels_screen.dart';

/// Grid of every enabled category from the fresh catalog.
class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key, required this.isTv});

  final bool isTv;

  @override
  Widget build(BuildContext context) {
    final catalogController = context.watch<CatalogController>();
    final catalog = catalogController.catalog;
    if (catalog == null) return const SizedBox.shrink();
    final categories = catalog.categories;
    final side = horizontalPaddingFor(isTv);
    return Column(
      children: <Widget>[
        GeminPageHeader(
          eyebrow: 'EXPLORE',
          title: 'Categories',
          subtitle:
              'Browse ${catalog.channels.length} live channels across ${categories.length} categories.',
          isTv: isTv,
          trailing: GeminRefreshButton(
            isTv: isTv,
            memoryKey: 'categories:refresh',
          ),
        ),
        Expanded(
          child: categories.isEmpty
              ? EmptyState(
                  icon: Icons.category_outlined,
                  title: 'No categories available',
                  message:
                      'The loaded sources did not include any enabled categories. Refresh to check for updates.',
                  isTv: isTv,
                  actionLabel: 'Refresh now',
                  onAction: () =>
                      refreshCatalogWithFeedback(context, catalogController),
                  actionMemoryKey: 'categories:empty-refresh',
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final gap = isTv ? 16.0 : 12.0;
                    final targetWidth = isTv ? 330.0 : 250.0;
                    final columns = (constraints.maxWidth / targetWidth)
                        .floor()
                        .clamp(1, 6);
                    return GridView.builder(
                      padding: EdgeInsets.fromLTRB(
                        side,
                        4,
                        side,
                        isTv ? 36 : 24,
                      ),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: gap,
                        mainAxisSpacing: gap,
                        mainAxisExtent: isTv ? 152 : 126,
                      ),
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final category = categories[index];
                        final memoryKey = 'categories:cat:${category.key}';
                        return CategoryCard(
                          category: category,
                          isTv: isTv,
                          memoryKey: memoryKey,
                          onOpen: () => openGeminCategory(
                            context,
                            categoryKey: category.key,
                            isTv: isTv,
                            restoreFocusKey: memoryKey,
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}
