from datetime import datetime

from database import SessionLocal
from models import Attendance


def mark_attendance(student_id, confidence):

    db = SessionLocal()

    today = datetime.now().strftime("%Y-%m-%d")
    current_time = datetime.now().strftime("%H:%M:%S")

    # Check if attendance is already marked today
    existing = db.query(Attendance).filter(
        Attendance.student_id == student_id,
        Attendance.date == today
    ).first()

    if existing:
        db.close()
        return {
            "status": "Already Marked",
            "date": today,
            "time": existing.time
        }

    # Create new attendance record
    attendance = Attendance(
        student_id=student_id,
        date=today,
        time=current_time,
        confidence=confidence,
        status="Present"
    )

    db.add(attendance)
    db.commit()
    db.refresh(attendance)

    db.close()

    return {
        "status": "Attendance Marked",
        "date": today,
        "time": current_time
    }