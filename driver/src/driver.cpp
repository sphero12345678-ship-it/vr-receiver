// Driver de SteamVR: visor virtual cuya pose viene del iPhone por UDP (puerto 5001).
#include <openvr_driver.h>

#ifdef _WIN32
#include <winsock2.h>
#include <ws2tcpip.h>
#else
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <unistd.h>
typedef int SOCKET;
#define INVALID_SOCKET (-1)
#define SOCKET_ERROR (-1)
#define closesocket close
#endif

#include <atomic>
#include <chrono>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <string>
#include <thread>

using namespace vr;

// ------------------------------------------------------------ ajustes
static const uint16_t kPosePort = 5001;
static const float kHeadHeight = 1.6f;        // ARKit arranca en (0,0,0): se sube a altura de cabeza
static const bool kPhoneUpsideDown = false;   // pon true si el movimiento sale invertido en X/Y
static const uint32_t kEyeW = 1280, kEyeH = 720;
static const float kDisplayHz = 60.0f;
static const float kIpd = 0.063f;

// ------------------------------------------------------------ pose por UDP
#pragma pack(push, 1)
struct PosePacket {            // mismo formato que Pose.swift: 40 bytes, little endian
    uint32_t seq;
    double ts;
    float px, py, pz;
    float qx, qy, qz, qw;
};
#pragma pack(pop)
static_assert(sizeof(PosePacket) == 40, "el paquete de pose debe medir 40 bytes");

class PoseReceiver {
public:
    bool Start(uint16_t port) {
#ifdef _WIN32
        WSADATA wsa;
        if (WSAStartup(MAKEWORD(2, 2), &wsa) != 0) return false;
#endif
        m_started = true;
        m_sock = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP);
        if (m_sock == INVALID_SOCKET) return false;
        sockaddr_in addr = {};
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = htonl(INADDR_ANY);
        addr.sin_port = htons(port);
        if (bind(m_sock, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) == SOCKET_ERROR) {
            closesocket(m_sock);
            m_sock = INVALID_SOCKET;
            return false;
        }
#ifdef _WIN32
        DWORD timeoutMs = 200;
        setsockopt(m_sock, SOL_SOCKET, SO_RCVTIMEO,
                   reinterpret_cast<const char*>(&timeoutMs), sizeof(timeoutMs));
#else
        timeval tv;
        tv.tv_sec = 0;
        tv.tv_usec = 200000;
        setsockopt(m_sock, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
#endif
        m_run = true;
        m_thread = std::thread([this]() { Loop(); });
        return true;
    }

    void Stop() {
        m_run = false;
        if (m_thread.joinable()) m_thread.join();
        if (m_sock != INVALID_SOCKET) { closesocket(m_sock); m_sock = INVALID_SOCKET; }
#ifdef _WIN32
        if (m_started) WSACleanup();
#endif
        m_started = false;
    }

    // false si nunca llego nada; age = segundos desde el ultimo paquete
    bool Get(PosePacket& out, double& age) {
        std::lock_guard<std::mutex> lock(m_mx);
        if (!m_have) return false;
        out = m_last;
        age = std::chrono::duration<double>(std::chrono::steady_clock::now() - m_rx).count();
        return true;
    }

private:
    void Loop() {
        char buf[256];
        while (m_run) {
            int n = recvfrom(m_sock, buf, sizeof(buf), 0, nullptr, nullptr);
            if (n != static_cast<int>(sizeof(PosePacket))) continue;   // timeout o paquete ajeno
            PosePacket p;
            std::memcpy(&p, buf, sizeof(p));
            std::lock_guard<std::mutex> lock(m_mx);
            m_last = p;
            m_have = true;
            m_rx = std::chrono::steady_clock::now();
        }
    }

    SOCKET m_sock = INVALID_SOCKET;
    bool m_started = false;
    std::atomic<bool> m_run{false};
    std::thread m_thread;
    std::mutex m_mx;
    PosePacket m_last = {};
    bool m_have = false;
    std::chrono::steady_clock::time_point m_rx;
};

// ------------------------------------------------------------ el visor
class HmdDevice : public ITrackedDeviceServerDriver, public IVRDisplayComponent {
public:
    explicit HmdDevice(PoseReceiver* rx) : m_rx(rx) {}
    ~HmdDevice() { Deactivate(); }

    EVRInitError Activate(uint32_t id) override {
        m_id = id;
        PropertyContainerHandle_t c = VRProperties()->TrackedDeviceToPropertyContainer(id);
        auto* p = VRProperties();
        p->SetStringProperty(c, Prop_TrackingSystemName_String, "vrreceiver");
        p->SetStringProperty(c, Prop_ModelNumber_String, "VRReceiver HMD");
        p->SetStringProperty(c, Prop_SerialNumber_String, "VRRECEIVER-HMD-001");
        p->SetStringProperty(c, Prop_ManufacturerName_String, "VRReceiver");
        p->SetBoolProperty(c, Prop_WillDriftInYaw_Bool, false);
        p->SetBoolProperty(c, Prop_DeviceIsWireless_Bool, false);
        p->SetFloatProperty(c, Prop_DisplayFrequency_Float, kDisplayHz);
        p->SetFloatProperty(c, Prop_UserIpdMeters_Float, kIpd);
        p->SetFloatProperty(c, Prop_UserHeadToEyeDepthMeters_Float, 0.0f);
        p->SetFloatProperty(c, Prop_SecondsFromVsyncToPhotons_Float, 0.011f);
        p->SetUint64Property(c, Prop_CurrentUniverseId_Uint64, 2);
        p->SetBoolProperty(c, Prop_IsOnDesktop_Bool, false);
        p->SetBoolProperty(c, Prop_DisplayDebugMode_Bool, true);

        m_run = true;
        m_thread = std::thread([this]() {
            while (m_run) {
                VRServerDriverHost()->TrackedDevicePoseUpdated(m_id, BuildPose(), sizeof(DriverPose_t));
                std::this_thread::sleep_for(std::chrono::milliseconds(4));
            }
        });
        VRDriverLog()->Log("vrreceiver: visor activado");
        return VRInitError_None;
    }

    void Deactivate() override {
        m_run = false;
        if (m_thread.joinable()) m_thread.join();
        m_id = k_unTrackedDeviceIndexInvalid;
    }

    void EnterStandby() override {}
    void* GetComponent(const char* name) override {
        if (std::strcmp(name, IVRDisplayComponent_Version) == 0)
            return static_cast<IVRDisplayComponent*>(this);
        return nullptr;
    }
    void DebugRequest(const char*, char* response, uint32_t size) override {
        if (size > 0) response[0] = '\0';
    }
    DriverPose_t GetPose() override { return BuildPose(); }

    // --- IVRDisplayComponent
    void GetWindowBounds(int32_t* x, int32_t* y, uint32_t* w, uint32_t* h) override {
        *x = 0; *y = 0; *w = 2 * kEyeW; *h = kEyeH;
    }
    bool IsDisplayOnDesktop() override { return true; }
    bool IsDisplayRealDisplay() override { return false; }
    void GetRecommendedRenderTargetSize(uint32_t* w, uint32_t* h) override {
        *w = kEyeW; *h = kEyeH;
    }
    void GetEyeOutputViewport(EVREye eye, uint32_t* x, uint32_t* y, uint32_t* w, uint32_t* h) override {
        *x = (eye == Eye_Left) ? 0 : kEyeW;
        *y = 0; *w = kEyeW; *h = kEyeH;
    }
    void GetProjectionRaw(EVREye, float* left, float* right, float* top, float* bottom) override {
        // ~90 grados horizontales, 16:9. Convencion de OpenVR: top negativo, bottom positivo.
        *left = -1.0f; *right = 1.0f;
        *top = -0.5625f; *bottom = 0.5625f;
    }
    DistortionCoordinates_t ComputeDistortion(EVREye, float u, float v) override {
        // sin distorsion: la correccion de lente la hace la app del iPhone
        DistortionCoordinates_t d;
        d.rfRed[0] = d.rfGreen[0] = d.rfBlue[0] = u;
        d.rfRed[1] = d.rfGreen[1] = d.rfBlue[1] = v;
        return d;
    }
    // sin "override" a proposito: segun la version del SDK esta funcion existe o no
    bool ComputeInverseDistortion(HmdVector2_t*, EVREye, uint32_t, float, float) { return false; }

private:
    DriverPose_t BuildPose() {
        DriverPose_t pose = {};
        pose.qWorldFromDriverRotation.w = 1.0;
        pose.qDriverFromHeadRotation.w = 1.0;
        pose.qRotation.w = 1.0;
        pose.deviceIsConnected = true;
        pose.willDriftInYaw = false;
        pose.shouldApplyHeadModel = false;
        pose.poseIsValid = false;
        pose.result = TrackingResult_Running_OutOfRange;

        PosePacket p;
        double age = 0;
        if (m_rx->Get(p, age) && age < 0.5) {
            float x = p.px, y = p.py, z = p.pz;
            float qx = p.qx, qy = p.qy, qz = p.qz, qw = p.qw;
            if (kPhoneUpsideDown) { x = -x; y = -y; qx = -qx; qy = -qy; }   // giro de 180 grados en Z
            pose.vecPosition[0] = x;
            pose.vecPosition[1] = y + kHeadHeight;
            pose.vecPosition[2] = z;
            pose.qRotation.w = qw;
            pose.qRotation.x = qx;
            pose.qRotation.y = qy;
            pose.qRotation.z = qz;
            pose.poseIsValid = true;
            pose.result = TrackingResult_Running_OK;
        }
        return pose;
    }

    PoseReceiver* m_rx;
    uint32_t m_id = k_unTrackedDeviceIndexInvalid;
    std::atomic<bool> m_run{false};
    std::thread m_thread;
};

// ------------------------------------------------------------ proveedor
class Provider : public IServerTrackedDeviceProvider {
public:
    EVRInitError Init(IVRDriverContext* ctx) override {
        VR_INIT_SERVER_DRIVER_CONTEXT(ctx);
        if (!m_rx.Start(kPosePort))
            VRDriverLog()->Log("vrreceiver: NO pude abrir el puerto UDP de pose (esta ocupado?)");
        else
            VRDriverLog()->Log("vrreceiver: escuchando la pose en el puerto 5001");
        m_hmd = new HmdDevice(&m_rx);
        VRServerDriverHost()->TrackedDeviceAdded("VRRECEIVER-HMD-001", TrackedDeviceClass_HMD, m_hmd);
        return VRInitError_None;
    }
    void Cleanup() override {
        delete m_hmd;
        m_hmd = nullptr;
        m_rx.Stop();
        VR_CLEANUP_SERVER_DRIVER_CONTEXT();
    }
    const char* const* GetInterfaceVersions() override { return k_InterfaceVersions; }
    void RunFrame() override {}
    bool ShouldBlockStandbyMode() override { return false; }
    void EnterStandby() override {}
    void LeaveStandby() override {}

private:
    PoseReceiver m_rx;
    HmdDevice* m_hmd = nullptr;
};

static Provider g_provider;

#ifdef _WIN32
#define VRR_EXPORT extern "C" __declspec(dllexport)
#else
#define VRR_EXPORT extern "C" __attribute__((visibility("default")))
#endif

VRR_EXPORT void* HmdDriverFactory(const char* name, int* returnCode) {
    if (std::strcmp(IServerTrackedDeviceProvider_Version, name) == 0) return &g_provider;
    if (returnCode) *returnCode = VRInitError_Init_InterfaceNotFound;
    return nullptr;
}
