import 'package:flutter/material.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:typed_data';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(primarySwatch: Colors.red),
    home: MeshController(),
  ));
}

class MeshController extends StatefulWidget {

  @override
  _MeshControllerState createState() => _MeshControllerState();
}

class _MeshControllerState extends State<MeshController> {
  String status = "Inactive";
  List<Map<String, String>> foundNodes = [];
  final String myDeviceName =
      "Node_${DateTime.now().millisecondsSinceEpoch % 10000}";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Techfest SOS Mesh")),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20),
            color:
                status == "Active" ? Colors.green[100] : Colors.red[100],
            child: Column(
              children: [
                Text("My Device: $myDeviceName",
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text("Status: $status",
                    style: TextStyle(fontSize: 18)),
              ],
            ),
          ),
          SizedBox(height: 10),
          ElevatedButton(
            onPressed: status == "Active" ? null : startMesh,
            child: Text(status == "Active"
                ? "MESH RUNNING"
                : "START MESH NODE"),
            style: ElevatedButton.styleFrom(
              backgroundColor:
                  status == "Active" ? Colors.green : Colors.red,
              foregroundColor: Colors.white,
              minimumSize: Size(200, 50),
            ),
          ),
          Divider(height: 30),
          Text("Nearby SOS Nodes Detected:",
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold)),
          Expanded(
            child: ListView.builder(
              itemCount: foundNodes.length,
              itemBuilder: (context, i) => Card(
                margin: EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                child: ListTile(
                  leading: Icon(Icons.wifi_tethering,
                      color: Colors.blue),
                  title: Text(foundNodes[i]['name']!),
                  subtitle:
                      Text("ID: ${foundNodes[i]['id']}"),
                  trailing: ElevatedButton(
                    child: Text("SEND SOS"),
                    onPressed: () =>
                        sendSOS(foundNodes[i]['id']!),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
Future<void> startMesh() async {
  try {
    // 🛑 STOP any previous Nearby activity (IMPORTANT)
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();

    // 🔐 Request permissions
    await [
      Permission.bluetooth,
      Permission.bluetoothAdvertise,
      Permission.bluetoothScan,
      Permission.location,
    ].request();

    // 🚀 Start Advertising
    await Nearby().startAdvertising(
      myDeviceName,
      Strategy.P2P_CLUSTER,
      onConnectionInitiated: (id, info) async {
        await Nearby().acceptConnection(
          id,
          onPayLoadRecieved: (endid, payload) {
            if (payload.type == PayloadType.BYTES) {
              String msg =
                  String.fromCharCodes(payload.bytes!);
              showSOSDialog(msg);
            }
          },
          onPayloadTransferUpdate:
              (endid, payloadTransferUpdate) {},
        );
      },
      onConnectionResult: (id, status) {
        print("Connection Result: $status");
      },
      onDisconnected: (id) {
        setState(() {
          foundNodes.removeWhere((n) => n['id'] == id);
        });
      },
    );

    // 🔍 Start Discovery
    await Nearby().startDiscovery(
      myDeviceName,
      Strategy.P2P_CLUSTER,
      onEndpointFound: (id, name, serviceId) {
        setState(() {
          if (!foundNodes.any((n) => n['id'] == id)) {
            foundNodes.add({'id': id, 'name': name});
          }
        });
      },
      onEndpointLost: (id) {
        setState(() {
          foundNodes.removeWhere((n) => n['id'] == id);
        });
      },
    );

    setState(() => status = "Active");
  } catch (e) {
    showError("Error: $e");
  }
}

  void sendSOS(String targetId) async {
    try {
      await Nearby().sendBytesPayload(
        targetId,
        Uint8List.fromList(
            "HELP REQUESTED FROM $myDeviceName"
                .codeUnits),
      );
      showError("SOS Sent!");
    } catch (e) {
      showError("Send failed: $e");
    }
  }

  void showSOSDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("⚠️ SOS RECEIVED",
            style: TextStyle(color: Colors.red)),
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () =>
                  Navigator.pop(context),
              child: Text("OK"))
        ],
      ),
    );
  }

  void showError(String msg) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }
}
