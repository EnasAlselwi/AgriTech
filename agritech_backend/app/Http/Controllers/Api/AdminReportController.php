<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\AdminReportFilterRequest;
use App\Models\Buyer;
use App\Models\DeviceKey;
use App\Models\DiseaseCaseLog;
use App\Models\Esp32Device;
use App\Models\Farm;
use App\Models\Farmer;
use App\Models\Field;
use App\Models\Product;
use App\Models\ReservationOrder;
use App\Models\Sensor;
use App\Models\SensorReading;
use App\Models\SupportTicket;
use App\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;

class AdminReportController extends Controller
{
    public function dashboardSummary(): JsonResponse
    {
        Gate::authorize('admin');

        return response()->json([
            'success' => true,
            'data' => [
                'users_total' => User::query()->count(),
                'farmers_count' => Farmer::query()->count(),
                'buyers_count' => Buyer::query()->count(),
                'farms_count' => Farm::query()->count(),
                'fields_count' => Field::query()->count(),
                'esp32_devices_active' => Esp32Device::query()->where('status', 'active')->count(),
                'sensors_active' => Sensor::query()->where('status', 'active')->count(),
                'products_pending' => Product::query()->where('publication_status', 'pending')->count(),
                'products_approved' => Product::query()->where('publication_status', 'approved')->count(),
                'orders_pending' => ReservationOrder::query()->where('order_status', 'pending')->count(),
                'orders_confirmed' => ReservationOrder::query()->where('order_status', 'confirmed')->count(),
                'orders_completed' => ReservationOrder::query()->where('order_status', 'completed')->count(),
                'open_support_tickets' => SupportTicket::query()->whereIn('ticket_status', ['open', 'in_progress'])->count(),
            ],
        ]);
    }

    public function overview(AdminReportFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $from = $filters['from_date'] ?? null;
        $to = $filters['to_date'] ?? null;

        $diagnosesQuery = DiseaseCaseLog::query();
        $readingsQuery = SensorReading::query();
        $ordersQuery = ReservationOrder::query();

        if ($from) {
            $diagnosesQuery->where('detected_at', '>=', $from);
            $readingsQuery->where('reading_timestamp', '>=', $from);
            $ordersQuery->where('order_date', '>=', $from);
        }

        if ($to) {
            $diagnosesQuery->where('detected_at', '<=', $to.' 23:59:59');
            $readingsQuery->where('reading_timestamp', '<=', $to.' 23:59:59');
            $ordersQuery->where('order_date', '<=', $to.' 23:59:59');
        }

        $avgMetrics = $readingsQuery->selectRaw(
            'COUNT(*) as readings_count, AVG(temperature) as avg_temperature, AVG(air_humidity) as avg_air_humidity, AVG(soil_humidity) as avg_soil_humidity'
        )->first();

        return response()->json([
            'success' => true,
            'data' => [
                'farmers_count' => Farmer::query()->count(),
                'active_farms_count' => Farm::query()->count(),
                'products_pending' => Product::query()->where('publication_status', 'pending')->count(),
                'products_approved' => Product::query()->where('publication_status', 'approved')->count(),
                'orders_count' => $ordersQuery->count(),
                'diagnoses_count' => $diagnosesQuery->count(),
                'connected_sensors' => Sensor::query()->where('status', 'active')->count(),
                'disconnected_sensors' => Sensor::query()->where('status', '!=', 'active')->count(),
                'readings_count' => (int) ($avgMetrics->readings_count ?? 0),
                'avg_temperature' => $avgMetrics->avg_temperature !== null ? round((float) $avgMetrics->avg_temperature, 2) : null,
                'avg_air_humidity' => $avgMetrics->avg_air_humidity !== null ? round((float) $avgMetrics->avg_air_humidity, 2) : null,
                'avg_soil_humidity' => $avgMetrics->avg_soil_humidity !== null ? round((float) $avgMetrics->avg_soil_humidity, 2) : null,
            ],
        ]);
    }

    public function products(AdminReportFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $query = Product::query();

        if (! empty($filters['from_date'])) {
            $query->where('created_at', '>=', $filters['from_date']);
        }
        if (! empty($filters['to_date'])) {
            $query->where('created_at', '<=', $filters['to_date'].' 23:59:59');
        }
        if (! empty($filters['currency'])) {
            $query->where('currency', $filters['currency']);
        }

        $byStatus = (clone $query)
            ->select('publication_status', DB::raw('COUNT(*) as total'))
            ->groupBy('publication_status')
            ->pluck('total', 'publication_status');

        $byCurrency = (clone $query)
            ->select('currency', DB::raw('COUNT(*) as total'), DB::raw('SUM(available_quantity) as total_scaled_quantity'))
            ->groupBy('currency')
            ->get();

        return response()->json([
            'success' => true,
            'data' => [
                'total_products' => $query->count(),
                'by_status' => [
                    'pending' => (int) ($byStatus['pending'] ?? 0),
                    'approved' => (int) ($byStatus['approved'] ?? 0),
                    'rejected' => (int) ($byStatus['rejected'] ?? 0),
                    'suspended' => (int) ($byStatus['suspended'] ?? 0),
                ],
                'by_currency' => $byCurrency,
            ],
        ]);
    }

    public function diagnoses(AdminReportFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $query = DiseaseCaseLog::query();

        if (! empty($filters['from_date'])) {
            $query->where('detected_at', '>=', $filters['from_date']);
        }
        if (! empty($filters['to_date'])) {
            $query->where('detected_at', '<=', $filters['to_date'].' 23:59:59');
        }
        if (! empty($filters['farm_id'])) {
            $query->where('farm_id', $filters['farm_id']);
        }

        $byDisease = (clone $query)
            ->leftJoin('diseases', 'disease_case_logs.disease_id', '=', 'diseases.disease_id')
            ->select(
                'disease_case_logs.disease_id',
                'diseases.name_ar',
                'diseases.name_en',
                DB::raw('COUNT(*) as cases_count'),
                DB::raw('AVG(disease_case_logs.confidence_score) as avg_confidence'),
            )
            ->groupBy('disease_case_logs.disease_id', 'diseases.name_ar', 'diseases.name_en')
            ->orderByDesc('cases_count')
            ->get();

        $avgConfidence = (clone $query)->avg('confidence_score');

        return response()->json([
            'success' => true,
            'data' => [
                'total_diagnoses' => $query->count(),
                'healthy_count' => (clone $query)
                    ->whereNull('disease_id')
                    ->where('predicted_label', 'Healthy')
                    ->count(),
                'avg_confidence_score' => $avgConfidence !== null ? round((float) $avgConfidence, 4) : null,
                'by_disease' => $byDisease,
            ],
        ]);
    }

    public function devices(AdminReportFilterRequest $request): JsonResponse
    {
        Gate::authorize('admin');

        $filters = $request->validated();
        $readingsQuery = SensorReading::query();

        if (! empty($filters['from_date'])) {
            $readingsQuery->where('reading_timestamp', '>=', $filters['from_date']);
        }
        if (! empty($filters['to_date'])) {
            $readingsQuery->where('reading_timestamp', '<=', $filters['to_date'].' 23:59:59');
        }

        $devicesByStatus = Esp32Device::query()
            ->select('status', DB::raw('COUNT(*) as total'))
            ->groupBy('status')
            ->pluck('total', 'status');

        $sensorsByStatus = Sensor::query()
            ->select('status', DB::raw('COUNT(*) as total'))
            ->groupBy('status')
            ->pluck('total', 'status');

        return response()->json([
            'success' => true,
            'data' => [
                'esp32_devices_total' => Esp32Device::query()->count(),
                'esp32_devices_by_status' => [
                    'active' => (int) ($devicesByStatus['active'] ?? 0),
                    'inactive' => (int) ($devicesByStatus['inactive'] ?? 0),
                    'maintenance' => (int) ($devicesByStatus['maintenance'] ?? 0),
                    'retired' => (int) ($devicesByStatus['retired'] ?? 0),
                ],
                'sensors_total' => Sensor::query()->count(),
                'sensors_by_status' => [
                    'active' => (int) ($sensorsByStatus['active'] ?? 0),
                    'inactive' => (int) ($sensorsByStatus['inactive'] ?? 0),
                    'maintenance' => (int) ($sensorsByStatus['maintenance'] ?? 0),
                    'error' => (int) ($sensorsByStatus['error'] ?? 0),
                ],
                'device_keys_active' => DeviceKey::query()->where('revoked', 0)->count(),
                'device_keys_revoked' => DeviceKey::query()->where('revoked', 1)->count(),
                'readings_in_period' => $readingsQuery->count(),
            ],
        ]);
    }
}
