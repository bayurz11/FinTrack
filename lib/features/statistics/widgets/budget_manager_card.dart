import 'package:flutter/material.dart';
import '../../../models/budget_model.dart';
import '../../../models/category_model.dart';

class BudgetManagerCard extends StatelessWidget {
  final List<BudgetModel> budgets;
  final List<CategoryModel> expenseCategories;
  final Color panelColor;
  final Color softSurfaceColor;
  final Color titleColor;
  final Color mutedColor;
  final List<BoxShadow> panelShadow;
  final String Function(double amount) formatCurrency;
  final String Function(int month) monthName;
  final String Function(int categoryId) categoryName;
  final VoidCallback onAdd;
  final ValueChanged<BudgetModel> onEdit;
  final ValueChanged<BudgetModel> onDelete;

  const BudgetManagerCard({
    super.key,
    required this.budgets,
    required this.expenseCategories,
    required this.panelColor,
    required this.softSurfaceColor,
    required this.titleColor,
    required this.mutedColor,
    required this.panelShadow,
    required this.formatCurrency,
    required this.monthName,
    required this.categoryName,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: panelColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: panelShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Kelola Budget',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: titleColor,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: expenseCategories.isEmpty ? null : onAdd,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (expenseCategories.isEmpty)
            Text(
              'Kategori pengeluaran belum tersedia.',
              style: TextStyle(color: mutedColor),
            )
          else if (budgets.isEmpty)
            Text(
              'Belum ada budget yang disimpan.',
              style: TextStyle(color: mutedColor),
            )
          else
            ...budgets.map((budget) {
              final budgetAmount = double.tryParse(budget.amount) ?? 0;
              final hasValidId = budget.id > 0;
              return Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: softSurfaceColor,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categoryName(budget.categoryId),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: titleColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${monthName(budget.month)} ${budget.year}',
                            style: TextStyle(fontSize: 12, color: mutedColor),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            formatCurrency(budgetAmount),
                            style: const TextStyle(
                              color: Color(0xFF2962FF),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          if (!hasValidId) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Budget perlu dimuat ulang sebelum bisa diedit.',
                              style: TextStyle(fontSize: 11, color: mutedColor),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: hasValidId ? () => onEdit(budget) : null,
                      icon: const Icon(Icons.edit_outlined),
                      color: const Color(0xFF2962FF),
                    ),
                    IconButton(
                      onPressed: hasValidId ? () => onDelete(budget) : null,
                      icon: const Icon(Icons.delete_outline),
                      color: Colors.red,
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
