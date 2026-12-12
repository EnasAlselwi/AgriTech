import { useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { motion } from 'framer-motion';
import { ArrowLeft, ArrowRight, Sparkles, Store } from 'lucide-react';
import Hero from '../components/home/Hero';
import ProductCard from '../components/home/ProductCard';
import ProductModal from '../components/modals/ProductModal';
import AppDownloadBanner from '../components/home/AppDownloadBanner';
import { useCart } from '../context/CartContext';
import { useSettings } from '../context/SettingsContext';

// الصفحة الرئيسية: الواجهة الترحيبية وأبرز المحاصيل المختارة مع زر الانتقال للمتجر
export default function HomePage({
  products = [],
  onWhatsAppOrder = () => {},
}) {
  const { addToCart } = useCart();
  const { isEnglish } = useSettings();
  const navigate = useNavigate();

  // حالة المحصول المحدد لفتح تفاصيله في النافذة المنبثقة
  const [selectedProduct, setSelectedProduct] = useState(null);

  // اختيار أبرز 4 محاصيل للعرض المختصر في الصفحة الرئيسية
  const featuredProducts = products.slice(0, 4);
  const NavArrow = isEnglish ? ArrowRight : ArrowLeft;

  // دالة الإضافة للطلب من داخل النافذة المنبثقة
  const handleModalAddToCart = (product, quantity, options = {}) => {
    addToCart(product, quantity, options);
    setSelectedProduct(null);
  };

  // دالة طلب حجز المحصول من داخل النافذة المنبثقة
  const handleModalReserve = (product, quantity = 1, options = {}) => {
    const unitPrice = options.unitPrice || options.selectedVariant?.price || product.price;
    const variantText = options.selectedVariant ? ` (${options.selectedVariant.label})` : '';
    const customName = `${product.name}${variantText}`;

    onWhatsAppOrder({
      ...product,
      name: customName,
      price: unitPrice,
      quantity,
      notes: options.notes || null,
    });
    setSelectedProduct(null);
  };

  return (
    <div className="w-full flex flex-col bg-transparent">
      {/* 1. الواجهة الترحيبية مع زر الانتقال المباشر إلى المتجر */}
      <Hero
        onSelectProduct={setSelectedProduct}
        onBrowseStore={() => navigate('/store')}
      />

      {/* 2. قسم أبرز المحاصيل المختارة مع زر الانتقال للمتجر الكامل */}
      <section id="coffee-products" className="w-full py-12 sm:py-16 bg-transparent">
        <div className="max-w-7xl mx-auto px-margin space-y-8">
          {/* ترويسة القسم وزر الانتقال إلى المتجر */}
          <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4 text-start">
            <div className="space-y-2">
              <div className="inline-flex items-center gap-1.5 px-3 py-1 rounded-full bg-[#E9F2E4] dark:bg-[#31691D]/20 text-[#31691D] dark:text-[#7BC662] border border-[#31691D]/20 dark:border-[#7BC662]/30 text-xs font-bold">
                <Sparkles className="w-3.5 h-3.5 text-[#D97706]" />
                <span>{isEnglish ? 'Featured Harvests' : 'مختارات الموسم'}</span>
              </div>
              <h2 className="font-headline-lg text-2xl sm:text-3xl font-extrabold text-[#1A2B15] dark:text-white tracking-tight">
                {isEnglish ? 'Featured Specialty Coffee Lots' : 'أبرز المحاصيل المختارة'}
              </h2>
              <p className="text-xs sm:text-sm text-[#556650] dark:text-gray-300 max-w-xl">
                {isEnglish
                  ? 'A curated selection of our finest Yemeni highland coffee harvests, ready for direct ordering.'
                  : 'باقة منتقاة من أجود محاصيل البن اليمني الجبلي الجاهزة للطلب المباشر.'}
              </p>
            </div>

            <Link
              to="/store"
              className="inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-[#31691D] hover:bg-[#255215] text-white text-xs sm:text-sm font-bold shadow-sm transition-all self-start sm:self-auto shrink-0"
            >
              <Store className="w-4 h-4" />
              <span>{isEnglish ? 'Go to Full Store' : 'عرض جميع المحاصيل في المتجر'}</span>
              <NavArrow className="w-4 h-4" />
            </Link>
          </div>

          {/* شبكة أبرز 4 محاصيل */}
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-space-lg">
            {featuredProducts.map((product, index) => (
              <motion.div
                key={product.id}
                initial={{ opacity: 0, y: 20 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{
                  duration: 0.4,
                  delay: index * 0.06,
                  ease: [0.22, 1, 0.36, 1],
                }}
              >
                <ProductCard
                  product={product}
                  index={index}
                  onClick={() => setSelectedProduct(product)}
                  onAddToCart={(p) => addToCart(p, 1)}
                  onWhatsAppOrder={onWhatsAppOrder}
                />
              </motion.div>
            ))}
          </div>
        </div>
      </section>

      {/* 3. بانر تحميل التطبيق الزراعي للهواتف الذكية */}
      <AppDownloadBanner />

      {/* 4. نافذة تفاصيل المنتج المنبثقة */}
      <ProductModal
        isOpen={Boolean(selectedProduct)}
        product={selectedProduct}
        onClose={() => setSelectedProduct(null)}
        onAddToCart={handleModalAddToCart}
        onReserve={handleModalReserve}
      />
    </div>
  );
}
