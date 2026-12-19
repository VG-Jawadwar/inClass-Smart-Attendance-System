import os
import numpy as np
from sklearn.metrics import r2_score, mean_absolute_error, mean_squared_error, accuracy_score, precision_score, recall_score, f1_score
from sklearn.metrics.pairwise import cosine_similarity

from database import SessionLocal
from models import Student

def evaluate_embeddings():
    db = SessionLocal()
    students = db.query(Student).all()
    db.close()

    if not students:
        print("No registered students found.")
        return

    y_true = []       # 1.0 for same person, 0.0 for different person
    y_scores = []     # Cosine similarity scores
    y_pred_bin = []   # 1 if score >= THRESHOLD else 0

    THRESHOLD = 0.48

    student_data = {}
    for s in students:
        if os.path.exists(s.embedding_file):
            arr = np.load(s.embedding_file)
            if arr.ndim == 1:
                arr = np.expand_dims(arr, axis=0)
            student_data[s.roll_no] = arr

    roll_nos = list(student_data.keys())

    # Evaluate Intra-Class (Same Person) and Inter-Class (Different Person) Pairs
    for i, roll1 in enumerate(roll_nos):
        embs1 = student_data[roll1]
        
        # Intra-class (Same student pairs)
        if len(embs1) > 1:
            for idx1 in range(len(embs1)):
                for idx2 in range(idx1 + 1, len(embs1)):
                    sim = float(cosine_similarity([embs1[idx1]], [embs1[idx2]])[0][0])
                    y_true.append(1.0)
                    y_scores.append(sim)
                    y_pred_bin.append(1 if sim >= THRESHOLD else 0)
        else:
            # Single embedding baseline: compare with self (sim = 1.0)
            sim = float(cosine_similarity([embs1[0]], [embs1[0]])[0][0])
            y_true.append(1.0)
            y_scores.append(sim)
            y_pred_bin.append(1 if sim >= THRESHOLD else 0)

        # Inter-class (Different student pairs)
        for j in range(i + 1, len(roll_nos)):
            roll2 = roll_nos[j]
            embs2 = student_data[roll2]
            for e1 in embs1:
                for e2 in embs2:
                    sim = float(cosine_similarity([e1], [e2])[0][0])
                    y_true.append(0.0)
                    y_scores.append(sim)
                    y_pred_bin.append(1 if sim >= THRESHOLD else 0)

    y_true = np.array(y_true)
    y_scores = np.array(y_scores)
    y_pred_bin = np.array(y_pred_bin)

    # Calculate Regression Metrics
    mse = mean_squared_error(y_true, y_scores)
    mae = mean_absolute_error(y_true, y_scores)
    r2 = r2_score(y_true, y_scores)

    # Calculate Classification Metrics
    acc = accuracy_score(y_true, y_pred_bin)
    prec = precision_score(y_true, y_pred_bin, zero_division=0)
    rec = recall_score(y_true, y_pred_bin, zero_division=0)
    f1 = f1_score(y_true, y_pred_bin, zero_division=0)

    print("\n" + "="*50)
    print("         FACE RECOGNITION EVALUATION METRICS       ")
    print("="*50)
    print(f" Total Evaluated Pair Comparisons : {len(y_true)}")
    print("-" * 50)
    print(" [REGRESSION METRICS (Similarity vs Ground Truth)]")
    print(f"  • R² Score (Coefficient of Det.) : {r2:.4f}")
    print(f"  • MAE (Mean Absolute Error)     : {mae:.4f}")
    print(f"  • MSE (Mean Squared Error)      : {mse:.4f}")
    print("-" * 50)
    print(" [CLASSIFICATION METRICS (Threshold = 0.48)]")
    print(f"  • Accuracy                      : {acc * 100:.2f}%")
    print(f"  • Precision                     : {prec * 100:.2f}%")
    print(f"  • Recall                        : {rec * 100:.2f}%")
    print(f"  • F1-Score                      : {f1 * 100:.2f}%")
    print("="*50 + "\n")

if __name__ == "__main__":
    evaluate_embeddings()

