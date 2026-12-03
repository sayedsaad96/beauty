# Beauty Commerce & Pro Supply — Post-V1 Product Roadmap

**Status:** Future-only exploration, not Android V1, not production Supabase V1 schema.  
**Source:** PRD v1.4 §32; Design v1.6 §40.  
**Decision:** Independent subsequent product release with its own commercial/legal/technical gate.  

## Vision

Beauty Shop for all eligible consumers, Pro Supply for working professionals, and verified sellers as an additional capability (not a new mandatory V1 role). No product payments, sellers, shipping, refund flows or Shop navigation in V1. Test unit economics and safety first.

## Roadmap-only requirements (not FR in V1 PRD)

- **EC-01 [Future]:** تصفح Shop مستقل مرخّص للمستخدمين الأربعة مع مخزون وسعر وSeller موثوق، وفصل واضح عن حجز الخدمة/التعاون.
- **EC-02 [Future]:** Seller Onboarding/KYB ومستندات النشاط/السياسات والضرائب ومتطلبات إدراج/تداول منتجات التجميل في مصر حسب الفئة، قبل نشر عروض منتجات.
- **EC-03 [Future]:** `products`, `product_variants`, `inventory`, `stock_reservations` منفصلة عن `services` و`resource_reservations`.
- **EC-04 [Future]:** Cart/Order/Payment/Refund/Fulfillment/Shipping/Return/Payout ledgers منفصلة عن `service_bookings` والـCollaboration external payment.
- **EC-05 [Future]:** دعم تعدد البائعين والعمولات والتسويات والمرتجعات، مع عرض التكلفة وهامش المساهمة الحقيقي لكل طلب.
- **EC-06 [Future]:** Pro Supply وباقات كمية أو إعادة طلب مستلزمات متكررة مع صلاحية مشتري تجاري، دون إلزام المستخدم بشراء منتجات لإكمال الحجز أو التعاون.
- **EC-07 [Future]:** الربط بين Portfolio Look ومنتج حقيقي معلن، مع تحقق الحقوق والمخزون والإعلانات والرعاية وتضارب المصالح.
- **EC-08 [Future]:** بوابات منفصلة لإطلاق Commerce: تحقق السوق والموردين، حماية المستهلك، هيئة الدواء/تنظيم المنتجات حسب الصنف، سياسة الاسترجاع، التوصيل، Payments، Tax، مكافحة الغش، حماية المستهلك، دعم العملاء، واختبار Contribution Margin/Return Rate.

## Future gate

Lawful cosmetics listings and claims, seller verification/KYB, Egyptian consumer law, tax, inventory reconciliation, payment acquiring, delivery/returns, seller settlements, unit contribution, rights-aware look-to-product links, and independent procurement/security review. Create a fresh Commerce PRD and ERD when approved; never automatically reuse service-booking payment logic.
