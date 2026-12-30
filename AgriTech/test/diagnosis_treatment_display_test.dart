import 'package:agritech/core/config/app_state.dart';
import 'package:agritech/features/diagnosis/presentation/pages/diagnosis_result_page.dart';
import 'package:agritech/models/agritech_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrapResultPage(DiagnosisRecordModel record) {
  final state = AppState()..selectDiagnosisResult(record);
  return AppStateScope(
    notifier: state,
    child: const MaterialApp(
      home: DiagnosisResultPage(),
    ),
  );
}

void main() {
  group('DiagnosisResultPage — Treatment & Error State Distinction', () {
    testWidgets('shows linked treatments when returned by Laravel', (tester) async {
      const record = DiagnosisRecordModel(
        id: '10',
        diseaseId: '1',
        diseaseName: 'أمراض فطرية (صدأ وتبقع الأوراق)',
        scientificName: 'Hemileia vastatrix / Cercospora',
        statusLabel: 'قيد المتابعة',
        statusType: 'followup',
        farmName: 'مزرعة الوادي',
        timestamp: '2026-12-27 18:00',
        confidencePercent: 95,
        actionSummary: 'رش وقائي بأكسيد النحاس الميكروني',
        badgeLabel: 'فحص AI',
        thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
        description: 'إصابة فطرية',
        severityLabel: 'يتطلب متابعة',
        incubationLabel: '10 - 14 يوماً',
        predictedLabel: 'Fungal_Disease',
        treatments: [
          DiagnosisTreatmentModel(
            id: '1',
            name: 'رش وقائي بأكسيد النحاس الميكروني',
            type: 'chemical',
          ),
          DiagnosisTreatmentModel(
            id: '3',
            name: 'تقليم الأفرع المصابة وتحسين التهوية',
            type: 'cultural',
          ),
        ],
        isSynced: true,
      );

      await tester.pumpWidget(_wrapResultPage(record));
      expect(find.text('2 إجراءات موصى بها'), findsOneWidget);
      expect(find.text('رش وقائي بأكسيد النحاس الميكروني'), findsOneWidget);
      expect(find.text('تقليم الأفرع المصابة وتحسين التهوية'), findsOneWidget);
      expect(find.text('راجع خطة العلاج المقترحة في تفاصيل المرض.'), findsNothing);
    });

    testWidgets('Healthy leaf never displays disease treatment cards', (tester) async {
      const record = DiagnosisRecordModel(
        id: '11',
        diseaseId: null,
        diseaseName: 'أوراق سليمة',
        scientificName: 'Coffea arabica (Healthy)',
        statusLabel: 'سليم',
        statusType: 'healthy',
        farmName: 'مزرعة الوادي',
        timestamp: '2026-12-27 18:00',
        confidencePercent: 99,
        actionSummary: 'لا توجد إصابة مرئية، استمر في المتابعة الدورية.',
        badgeLabel: 'سليم',
        thumbnailAsset: 'lib/assets/images/diag_thumb_healthy.png',
        description: '',
        severityLabel: 'سليم',
        incubationLabel: '-',
        predictedLabel: 'Healthy',
        treatments: [],
        isSynced: true,
      );

      await tester.pumpWidget(_wrapResultPage(record));
      expect(find.text('حالة سليمة'), findsOneWidget);
      expect(find.text('استمر في الوقاية والمتابعة الدورية'), findsOneWidget);
      expect(find.text('راجع خطة العلاج المقترحة في تفاصيل المرض.'), findsNothing);
    });

    testWidgets('distinguishes unmapped disease (diseaseId == null) from missing treatments', (tester) async {
      const unmapped = DiagnosisRecordModel(
        id: '12',
        diseaseId: null,
        diseaseName: 'تبقع الفوما',
        scientificName: 'Phoma costarricensis',
        statusLabel: 'قيد المتابعة',
        statusType: 'followup',
        farmName: 'مزرعة الوادي',
        timestamp: '2026-12-27 18:00',
        confidencePercent: 96,
        actionSummary:
            'لم يتم ربط هذا التصنيف بسجل مرضي في قاعدة البيانات حالياً. يرجى مراجعة المرشد الزراعي.',
        badgeLabel: 'فحص AI',
        thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
        description: '',
        severityLabel: 'يتطلب متابعة',
        incubationLabel: '10 - 14 يوماً',
        predictedLabel: 'Phoma',
        treatments: [],
        isSynced: true,
      );

      await tester.pumpWidget(_wrapResultPage(unmapped));
      expect(find.text('تصنيف غير مرتبط بقاعدة الأمراض'), findsOneWidget);
      expect(find.text('راجع خطة العلاج المقترحة في تفاصيل المرض.'), findsNothing);
    });

    testWidgets('distinguishes known disease with zero linked treatments', (tester) async {
      const noTreatments = DiagnosisRecordModel(
        id: '13',
        diseaseId: '3',
        diseaseName: 'تبقع الفوما',
        scientificName: 'Phoma costarricensis',
        statusLabel: 'قيد المتابعة',
        statusType: 'followup',
        farmName: 'مزرعة الوادي',
        timestamp: '2026-12-27 18:00',
        confidencePercent: 96,
        actionSummary:
            'تم التعرف على المرض ولكن لا توجد خطط علاجية مسجلة له في قاعدة البيانات حالياً.',
        badgeLabel: 'فحص AI',
        thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
        description: '',
        severityLabel: 'يتطلب متابعة',
        incubationLabel: '10 - 14 يوماً',
        predictedLabel: 'Phoma',
        treatments: [],
        isSynced: true,
      );

      await tester.pumpWidget(_wrapResultPage(noTreatments));
      expect(find.text('لا توجد خطط علاجية مسجلة حالياً'), findsOneWidget);
    });

    testWidgets('distinguishes sync failure message when offline or API failed', (tester) async {
      const unsynced = DiagnosisRecordModel(
        id: 'local-1',
        diseaseId: 'local-Miner',
        diseaseName: 'حفار أوراق البن',
        scientificName: 'Leucoptera coffeella',
        statusLabel: 'فحص محلي',
        statusType: 'followup',
        farmName: 'مزرعة الوادي',
        timestamp: '2026-12-27 18:00',
        confidencePercent: 91,
        actionSummary: 'تقليم الأوراق المصابة',
        badgeLabel: 'فحص AI',
        thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
        description: '',
        severityLabel: 'يتطلب متابعة',
        incubationLabel: '10 - 14 يوماً',
        predictedLabel: 'Miner',
        treatments: [],
        isSynced: false,
        syncErrorType: 'timeout',
        syncErrorMessage: 'انتهت مهلة انتظار استجابة الخادم.',
      );

      await tester.pumpWidget(_wrapResultPage(unsynced));
      expect(find.text('بانتظار المزامنة'), findsOneWidget);
      expect(find.text('تعذرت مزامنة التوصيات من الخادم'), findsOneWidget);
      expect(find.text('انتهت مهلة انتظار استجابة الخادم.'), findsOneWidget);
    });

    testWidgets('Miner displays insect-control neem treatment, never copper oxide', (tester) async {
      const minerRecord = DiagnosisRecordModel(
        id: '8',
        diseaseId: '2',
        diseaseName: 'حفار أوراق البن',
        scientificName: 'Leucoptera coffeella',
        statusLabel: 'قيد المتابعة',
        statusType: 'followup',
        farmName: 'مزرعة الوادي الشرقي',
        timestamp: '2026-12-27 19:43:01',
        confidencePercent: 95,
        actionSummary: 'مستخلص زيت النيم العضوي',
        badgeLabel: 'فحص AI',
        thumbnailAsset: 'lib/assets/images/sample_leaf_rust.png',
        description: 'أنفاق متعرجة وجافة داخل نسيج الورقة.',
        severityLabel: 'يتطلب متابعة',
        incubationLabel: '10 - 14 يوماً',
        predictedLabel: 'Miner',
        treatments: [
          DiagnosisTreatmentModel(
            id: '2',
            name: 'مستخلص زيت النيم العضوي',
            type: 'organic',
          ),
          DiagnosisTreatmentModel(
            id: '3',
            name: 'تقليم الأفرع المصابة وتحسين التهوية',
            type: 'cultural',
          ),
        ],
        isSynced: true,
      );

      await tester.pumpWidget(_wrapResultPage(minerRecord));
      expect(find.text('حفار أوراق البن'), findsOneWidget);
      expect(find.text('95%'), findsOneWidget);
      expect(find.text('مستخلص زيت النيم العضوي'), findsOneWidget);
      expect(find.text('تقليم الأفرع المصابة وتحسين التهوية'), findsOneWidget);
      expect(find.textContaining('أكسيد النحاس'), findsNothing);
    });
  });
}
