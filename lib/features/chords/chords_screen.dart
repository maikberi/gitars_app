import 'package:flutter/material.dart';

import '../../data/models/chord.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/chord_card.dart';
import '../../core/widgets/search_field.dart';
import '../../core/widgets/state_views.dart';

class ChordsScreen extends StatefulWidget {
  const ChordsScreen({super.key});

  @override
  State<ChordsScreen> createState() => _ChordsScreenState();
}

class _ChordsScreenState extends State<ChordsScreen> {
  final _searchController = TextEditingController();
  String? _type;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = ChordShape.names
        .where((name) =>
            _type == null ||
            name.replaceFirst(RegExp(r'^[A-G]#?'), '') == _type)
        .where((c) => c
            .toLowerCase()
            .contains(ChordShape.normalize(_query).toLowerCase()))
        .toList();

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Text(
              'Аккорды',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 24,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: AppSearchField(
              controller: _searchController,
              hintText: 'Поиск аккорда...',
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          SizedBox(
              height: 58,
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                scrollDirection: Axis.horizontal,
                children: [
                  for (final type in [null, ...ChordShape.types])
                    Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(type == null
                              ? 'Все'
                              : type.isEmpty
                                  ? 'Мажор'
                                  : type == 'm'
                                      ? 'Минор'
                                      : type),
                          selected: _type == type,
                          showCheckmark: false,
                          onSelected: (v) =>
                              setState(() => _type = v ? type : null),
                        )),
                ],
              )),
          Expanded(
            child: filtered.isEmpty
                ? const EmptyView(message: 'Аккорд не найден')
                : GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 175,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.80,
                    ),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) =>
                        ChordCard(name: filtered[index]),
                  ),
          ),
        ],
      ),
    );
  }
}
