import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'agora_config.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  RtcEngine? _engine;
  int? _remoteUid;
  bool _isJoined = false;
  bool _remoteJoined = false;
  bool _localVideoReady = false;
  bool _isInitializing = false;

  Future<void> initAgora() async {
    setState(() => _isInitializing = true);

    // 1️⃣ Minta izin kamera & mic
    await [Permission.microphone, Permission.camera].request();

    // 2️⃣ Inisialisasi engine
    _engine = createAgoraRtcEngine();
    await _engine!.initialize(const RtcEngineContext(appId: AgoraConfig.appId));

    // 3️⃣ Set event handler
    _engine!.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          debugPrint("✅ Local user joined: ${connection.channelId}");
          setState(() {
            _isJoined = true;
            _localVideoReady = true;
          });
          _checkBothJoined();
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          debugPrint("👤 Remote user joined: $remoteUid");
          setState(() {
            _remoteUid = remoteUid;
            _remoteJoined = true;
          });
          _checkBothJoined();
        },
        onUserOffline:
            (
              RtcConnection connection,
              int remoteUid,
              UserOfflineReasonType reason,
            ) {
              debugPrint("🚪 Remote user left: $remoteUid");
              setState(() {
                _remoteUid = null;
                _remoteJoined = false;
              });
            },
      ),
    );

    // 4️⃣ Aktifkan video
    await _engine!.enableVideo();
    await _engine!.startPreview();
    await _engine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);

    // 5️⃣ Gabung ke channel
    await _engine!.joinChannel(
      token: AgoraConfig.token.isEmpty ? "" : AgoraConfig.token,
      channelId: AgoraConfig.channelName,
      uid: 0,
      options: const ChannelMediaOptions(
        channelProfile: ChannelProfileType.channelProfileCommunication,
        clientRoleType: ClientRoleType.clientRoleBroadcaster,
        publishCameraTrack: true,
        publishMicrophoneTrack: true,
        autoSubscribeAudio: true,
        autoSubscribeVideo: true,
      ),
    );

    setState(() => _isInitializing = false);
  }

  void _checkBothJoined() {
    if (_isJoined && _remoteJoined) {
      debugPrint("🔥 KEDUA PENGGUNA SUDAH TERHUBUNG 🔥");
    }
  }

  Future<void> _leaveChannel() async {
    await _engine?.leaveChannel();
    await _engine?.release();
    setState(() {
      _engine = null;
      _isJoined = false;
      _remoteUid = null;
      _remoteJoined = false;
      _localVideoReady = false;
    });
    debugPrint("📴 Keluar dari channel");
  }

  Widget _remoteVideo() {
    if (_remoteUid != null) {
      return AgoraVideoView(
        controller: VideoViewController.remote(
          rtcEngine: _engine!,
          connection: const RtcConnection(channelId: AgoraConfig.channelName),
          canvas: VideoCanvas(uid: _remoteUid),
        ),
      );
    } else {
      return Container(
        color: Colors.black87,
        child: const Center(
          child: Text(
            'Menunggu pengguna lain join...',
            style: TextStyle(color: Colors.white, fontSize: 16),
          ),
        ),
      );
    }
  }

  Widget _localVideo() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: AgoraVideoView(
          controller: VideoViewController(
            rtcEngine: _engine!,
            canvas: const VideoCanvas(uid: 0),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _engine?.leaveChannel();
    _engine?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bothConnected = _isJoined && _remoteJoined;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Video Call - Agora"),
        backgroundColor: bothConnected ? Colors.green : Colors.grey,
      ),
      body: SafeArea(
        child: _isJoined
            ? Stack(
                children: [
                  Center(child: _remoteVideo()),
                  Positioned(
                    right: 16,
                    top: 16,
                    width: 120,
                    height: 160,
                    child: _localVideoReady ? _localVideo() : const SizedBox(),
                  ),
                ],
              )
            : Container(
                color: Colors.black87,
                child: Center(
                  child: _isInitializing
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.videocam,
                              color: Colors.white,
                              size: 60,
                            ),
                            const SizedBox(height: 20),
                            const Text(
                              'Tekan tombol di bawah untuk join call',
                              style: TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 20),
                            ElevatedButton.icon(
                              onPressed: initAgora,
                              icon: const Icon(Icons.call),
                              label: const Text("Join Call"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 30,
                                  vertical: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
      ),
      floatingActionButton: _isJoined
          ? FloatingActionButton(
              backgroundColor: Colors.red,
              onPressed: _leaveChannel,
              child: const Icon(Icons.call_end),
            )
          : null,
    );
  }
}
