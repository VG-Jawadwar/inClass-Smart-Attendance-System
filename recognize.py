import os
import cv2
from insightface.app import FaceAnalysis

from similarity import find_best_match

import numpy as np

# Initialize InsightFace model
app = FaceAnalysis(name="buffalo_l")
app.prepare(ctx_id=0)


def update_student_embedding(roll_no, new_embedding, max_embeddings=15):
    """Continuously update stored embeddings with new recognized face samples."""
    embedding_path = f"embeddings/{roll_no}.npy"
    if not os.path.exists(embedding_path):
        return

    stored = np.load(embedding_path)
    if stored.ndim == 1:
        stored = np.expand_dims(stored, axis=0)

    # Append new embedding
    updated = np.vstack([stored, new_embedding])

    # Keep the latest max_embeddings to maintain optimal speed & adaptation
    if len(updated) > max_embeddings:
        updated = updated[-max_embeddings:]

    np.save(embedding_path, updated)


def recognize_student(image_path):

    # Read image
    image = cv2.imread(image_path)

    if image is None:
        return None, "Unable to read image"

    # Detect faces
    faces = app.get(image)

    # 1. Check for missing or multiple faces
    if len(faces) == 0:
        return None, "No face detected"

    if len(faces) > 1:
        return None, "Multiple faces detected. Only single face image is allowed."

    # Take the single detected face
    face = faces[0]

    # 2. Crop face region using OpenCV and overwrite image file with face crop
    bbox = face.bbox.astype(int)
    x1, y1, x2, y2 = bbox[0], bbox[1], bbox[2], bbox[3]

    fw = x2 - x1
    fh = y2 - y1
    margin_w = int(fw * 0.15)
    margin_h = int(fh * 0.15)

    h, w, _ = image.shape
    crop_x1 = max(0, x1 - margin_w)
    crop_y1 = max(0, y1 - margin_h)
    crop_x2 = min(w, x2 + margin_w)
    crop_y2 = min(h, y2 + margin_h)

    cropped_face = image[crop_y1:crop_y2, crop_x1:crop_x2]
    if cropped_face.size > 0:
        cv2.imwrite(image_path, cropped_face)

    # Get embedding
    embedding = face.embedding

    # Compare with registered students
    student, score = find_best_match(embedding)

    # Confidence threshold (InsightFace buffalo_l standard recommendation is 0.48 - 0.50)
    THRESHOLD = 0.48

    if student is None or score < THRESHOLD:
        return None, "Unknown Student"

    # Continuous Learning: Automatically update student embeddings when confidence is high
    AUTO_UPDATE_THRESHOLD = 0.63
    if score >= AUTO_UPDATE_THRESHOLD:
        update_student_embedding(student.roll_no, embedding)

    return {
        "student": student,
        "confidence": float(score)
    }, None