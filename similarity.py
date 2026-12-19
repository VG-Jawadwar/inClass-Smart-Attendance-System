import os
import numpy as np

from sklearn.metrics.pairwise import cosine_similarity

from database import SessionLocal
from models import Student


EMBEDDING_FOLDER = "embeddings"


def find_best_match(input_embedding):

    db = SessionLocal()

    students = db.query(Student).all()

    best_student = None
    best_score = -1.0

    for student in students:

        embedding_path = student.embedding_file

        if not os.path.exists(embedding_path):
            continue

        stored_embedding = np.load(embedding_path)

        # Handle both 1D (single embedding) and 2D (multiple embeddings) arrays
        if stored_embedding.ndim == 1:
            stored_embedding = np.expand_dims(stored_embedding, axis=0)

        scores = cosine_similarity(
            [input_embedding],
            stored_embedding
        )[0]

        max_score = float(np.max(scores))

        if max_score > best_score:

            best_score = max_score

            best_student = student

    db.close()

    return best_student, best_score