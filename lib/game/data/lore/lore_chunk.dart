import 'package:objectbox/objectbox.dart';

/// A single retrievable lore passage (ADR-06 §3).
///
/// [embedding] is an HNSW-indexed vector for semantic similarity search; it is
/// populated by the (not-yet-built) ingest pipeline. Dimensions target a small
/// local sentence-embedding model.
@Entity()
class LoreChunk {
  LoreChunk({
    this.id = 0,
    this.title = '',
    this.body = '',
    this.sourceRef = '',
    this.embedding,
  });

  @Id()
  int id;

  String title;
  String body;
  String sourceRef;

  @HnswIndex(dimensions: 384)
  @Property(type: PropertyType.floatVector)
  List<double>? embedding;
}
