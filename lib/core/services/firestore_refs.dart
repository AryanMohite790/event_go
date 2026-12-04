import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreRefs {
  static final FirebaseFirestore db = FirebaseFirestore.instance;

  static CollectionReference> get users =>
      db.collection('users');
  static CollectionReference> get communities =>
      db.collection('communities');
  static CollectionReference> get events =>
      db.collection('events');
  static CollectionReference> get tickets =>
      db.collection('tickets');
}