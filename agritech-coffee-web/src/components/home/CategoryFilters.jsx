import { Search, X, ArrowUpDown, RotateCcw, Package, Heart } from 'lucide-react';
import { useSettings } from '../../context/SettingsContext';
import { CATEGORIES } from '../../data/mockData';

// مكوّن شريط البحث والفلترة والفرز الموحّد بألوان الهوية الكريمية والأخضر الزيتوني الأصيلة
export default function CategoryFilters({
  selectedCategory = 'all',
  onSelectCategory = () => {},
  categories = CATEGORIES,
  productsCount = 0,
  searchQuery = '',
  onSearchChange = () => {},
  sortBy = 'featured',
  onSortChange = () => {},
  onResetFilters = () => {},
  showFavoritesFilter = false,
  favoritesOnly = false,
  onToggleFavoritesOnly = () => {},
  favoritesCount = 0,
}) {
  const { t, isEnglish } = useSettings();

  // التحقق من تفعيل أي فلتر أو بحث لإظهار زر إعادة الضبط السريع
  const hasActiveFilters = searchQuery.trim() !== '' || selectedCategory !== 'all' || sortBy !== 'featured' || favoritesOnly;

  return (
    <div className="w-full rounded-2xl bg-[#F9FBF7] dark:bg-[#191F1A] border border-primary/15 dark:border-[#7BC662]/15 shadow-sm p-4 space-y-3.5 text-start transition-colors">
      {/* 1. الصف العلوي: حقل البحث الفوري + قائمة الفرز + شارة عدد المحاصيل */}
      <div className="flex flex-col md:flex-row items-stretch md:items-center gap-3">
        {/* حقل البحث الفوري مع أيقونة داخلية وزر مسح سريع */}
        <div className="relative flex-1">
          <div className="absolute inset-y-0 start-0 flex items-center ps-3.5 pointer-events-none text-primary/60 dark:text-[#7BC662]/70">
            <Search className="w-4 h-4" />
          </div>
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => onSearchChange(e.target.value)}
            placeholder={t('filters.searchPlaceholder')}
            className="w-full h-11 ps-10 pe-10 rounded-xl bg-surface/80 dark:bg-[#121713] border border-primary/15 dark:border-[#7BC662]/20 focus:outline-none focus:border-primary focus:ring-2 focus:ring-primary/15 dark:focus:border-[#7BC662]/60 dark:focus:ring-[#7BC662]/15 text-xs sm:text-sm text-on-surface dark:text-[#e2e5e0] placeholder:text-on-surface-variant/70 dark:placeholder:text-[#9ea699]/70 transition-all"
          />
          {searchQuery && (
            <button
              type="button"
              onClick={() => onSearchChange('')}
              aria-label={isEnglish ? 'Clear search' : 'مسح البحث'}
              className="absolute inset-y-0 end-0 flex items-center pe-3 text-on-surface-variant hover:text-primary dark:text-[#9ea699] dark:hover:text-[#7BC662] transition-colors cursor-pointer"
            >
              <X className="w-4 h-4" />
            </button>
          )}
        </div>

        {/* قائمة الفرز وعداد النتائج وزر إعادة الضبط بنفس ارتفاع حقل البحث */}
        <div className="flex flex-wrap sm:flex-nowrap items-center gap-2.5 shrink-0">
          {/* قائمة الفرز المتطابقة بارتفاع وشكل حقل البحث */}
          <div className="flex-1 sm:flex-none h-11 inline-flex items-center gap-2 px-3.5 rounded-xl bg-surface/80 dark:bg-[#121713] border border-primary/15 dark:border-[#7BC662]/20 focus-within:border-primary focus-within:ring-2 focus-within:ring-primary/15 transition-all">
            <ArrowUpDown className="w-4 h-4 text-primary dark:text-[#7BC662] shrink-0" />
            <label
              htmlFor="products-sort-select"
              className="text-xs text-on-surface-variant dark:text-[#9ea699] font-medium hidden lg:inline whitespace-nowrap"
            >
              {t('filters.sortByLabel')}
            </label>
            <select
              id="products-sort-select"
              value={sortBy}
              onChange={(e) => onSortChange(e.target.value)}
              className="w-full sm:w-auto bg-transparent text-xs sm:text-sm font-semibold text-on-surface dark:text-[#e2e5e0] focus:outline-none cursor-pointer pe-1"
            >
              <option value="featured" className="bg-[#F9FBF7] text-[#1A2B15] dark:bg-[#191F1A] dark:text-[#e2e5e0]">
                {t('filters.sortFeatured')}
              </option>
              <option value="price-asc" className="bg-[#F9FBF7] text-[#1A2B15] dark:bg-[#191F1A] dark:text-[#e2e5e0]">
                {t('filters.sortPriceAsc')}
              </option>
              <option value="price-desc" className="bg-[#F9FBF7] text-[#1A2B15] dark:bg-[#191F1A] dark:text-[#e2e5e0]">
                {t('filters.sortPriceDesc')}
              </option>
            </select>
          </div>

          {/* شارة هادئة تعرض عدد المحاصيل المعروضة حالياً */}
          <div className="h-11 inline-flex items-center gap-1.5 px-3.5 rounded-xl bg-primary-container/70 dark:bg-[#232b24] border border-primary/15 dark:border-[#7BC662]/20 text-xs font-semibold text-primary dark:text-[#7BC662] whitespace-nowrap shrink-0">
            <Package className="w-3.5 h-3.5 text-primary dark:text-[#7BC662] shrink-0" />
            <span>
              {productsCount} {t('filters.itemsCount')}
            </span>
          </div>

          {/* زر إعادة ضبط الفلاتر السريع عند تفعيل البحث أو التصنيف */}
          {hasActiveFilters && (
            <button
              type="button"
              onClick={onResetFilters}
              title={t('filters.resetFilters')}
              aria-label={t('filters.resetFilters')}
              className="h-11 inline-flex items-center justify-center gap-1.5 px-3.5 rounded-xl bg-transparent hover:bg-primary-container/70 dark:hover:bg-[#7BC662]/10 text-primary dark:text-[#7BC662] border border-primary/30 dark:border-[#7BC662]/30 text-xs font-bold transition-colors cursor-pointer shrink-0"
            >
              <RotateCcw className="w-3.5 h-3.5" />
              <span className="hidden sm:inline">{t('filters.resetFilters')}</span>
            </button>
          )}
        </div>
      </div>

      {/* 2. شريط أزرار تصنيف المحاصيل مع الالتفاف المرن على شاشة الهاتف لمنع قص الكلمات عند الحافة اليسرى */}
      <div className="pt-2.5 border-t border-primary/10 dark:border-[#7BC662]/15">
        <div className="flex flex-wrap items-center gap-2 pb-0.5">
          {categories.map((category) => {
            const isSelected = selectedCategory === category.id;
            const categoryLabel = isEnglish
              ? (category.name_en || category.name)
              : category.name;

            return (
              <button
                key={category.id}
                type="button"
                onClick={() => onSelectCategory(category.id)}
                aria-pressed={isSelected}
                className={`shrink-0 whitespace-nowrap px-4 py-2 rounded-xl text-xs sm:text-sm transition-all cursor-pointer select-none ${
                  isSelected
                    ? 'bg-primary text-on-primary font-semibold shadow-xs'
                    : 'bg-primary/5 text-on-surface hover:bg-primary/10 font-medium dark:bg-[#232b24] dark:text-[#d5dbd3] dark:hover:bg-[#2c362d]'
                }`}
              >
                {categoryLabel}
              </button>
            );
          })}

          {/* خيار الفلترة السريع لعرض المحاصيل المحفوظة في المفضلة فقط مع عداد المحفوظات */}
          {showFavoritesFilter && (
            <button
              type="button"
              onClick={onToggleFavoritesOnly}
              aria-pressed={favoritesOnly}
              className={`shrink-0 whitespace-nowrap inline-flex items-center gap-1.5 px-4 py-2 rounded-xl text-xs sm:text-sm transition-all cursor-pointer select-none ${
                favoritesOnly
                  ? 'bg-primary text-on-primary font-semibold shadow-xs'
                  : 'bg-primary/5 text-on-surface hover:bg-primary/10 font-medium dark:bg-[#232b24] dark:text-[#d5dbd3] dark:hover:bg-[#2c362d]'
              }`}
            >
              <Heart className={`w-3.5 h-3.5 ${favoritesOnly ? 'fill-current' : 'text-[#C23B2B]'}`} />
              <span>{isEnglish ? 'Favorites only' : 'المفضلة فقط'}</span>
              <span
                className={`px-1.5 py-0.5 rounded-full text-[11px] font-bold leading-none ${
                  favoritesOnly
                    ? 'bg-white/20 text-on-primary'
                    : 'bg-primary/10 text-primary dark:bg-[#7BC662]/15 dark:text-[#7BC662]'
                }`}
              >
                {favoritesCount}
              </span>
            </button>
          )}
        </div>
      </div>
    </div>
  );
}
