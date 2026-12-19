# import cv2
# import numpy as np
# import os

# from insightface.app import FaceAnalysis

# app = FaceAnalysis()

# app.prepare(ctx_id=0)

# EMBEDDING_FOLDER = "embeddings"

# os.makedirs(EMBEDDING_FOLDER, exist_ok=True)


# def register_student(image_path, roll_no):

#     image = cv2.imread(image_path)

#     faces = app.get(image)

#     if len(faces) == 0:

#         return None

#     embedding = faces[0].embedding

#     save_path = os.path.join(
#         EMBEDDING_FOLDER,
#         f"{roll_no}.npy"
#     )

#     np.save(save_path, embedding)

#     return save_path

import os
import cv2
import numpy as np

from insightface.app import FaceAnalysis

from database import SessionLocal
from models import Student

app = FaceAnalysis(name="buffalo_l")
app.prepare(ctx_id=0)

def register_student(name, roll_no, image_paths):

    embeddings = []
    multiple_faces_found = False

    for image_path in image_paths:

        image = cv2.imread(image_path)

        if image is None:
            continue

        faces = app.get(image)

        # Reject images with multiple faces
        if len(faces) > 1:
            multiple_faces_found = True
            continue

        if len(faces) == 0:
            continue

        face = faces[0]

        # Crop face region using OpenCV and save cropped face to disk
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

        embedding = face.embedding

        embeddings.append(embedding)

    if len(embeddings) == 0:
        if multiple_faces_found:
            raise Exception("Multiple faces detected in uploaded image(s). Only single face image is allowed.")
        else:
            raise Exception("No valid face images found.")

    new_embeddings = np.array(embeddings)
    embedding_path = f"embeddings/{roll_no}.npy"

    # If student already registered, append new embeddings to existing array
    if os.path.exists(embedding_path):
        existing = np.load(embedding_path)
        if existing.ndim == 1:
            existing = np.expand_dims(existing, axis=0)
        final_embeddings = np.vstack([existing, new_embeddings])
    else:
        final_embeddings = new_embeddings

    np.save(
        embedding_path,
        final_embeddings
    )

    db = SessionLocal()

    existing_student = db.query(Student).filter(Student.roll_no == roll_no).first()
    if existing_student:
        existing_student.name = name
        existing_student.embedding_file = embedding_path
    else:
        student = Student(
            name=name,
            roll_no=roll_no,
            embedding_file=embedding_path
        )
        db.add(student)

    db.commit()

    db.close()