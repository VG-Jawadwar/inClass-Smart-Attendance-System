# import shutil

# from fastapi import FastAPI
# from fastapi import UploadFile
# from fastapi import File
# from fastapi import Form

# from database import SessionLocal

# from models import Student

# from register import register_student

# app = FastAPI()


# @app.post("/register")

# async def register(

#         name: str = Form(...),

#         roll_no: str = Form(...),

#         image: UploadFile = File(...)

# ):

#     image_path = f"uploads/{roll_no}.jpg"

#     with open(image_path, "wb") as buffer:

#         shutil.copyfileobj(image.file, buffer)

#     embedding = register_student(

#         image_path,

#         roll_no

#     )

#     if embedding is None:

#         return {

#             "message": "Face Not Found"

#         }

#     db = SessionLocal()

#     student = Student(

#         name=name,

#         roll_no=roll_no,

#         embedding_file=embedding

#     )

#     db.add(student)

#     db.commit()

#     db.close()

#     return {

#         "message": "Student Registered"

#     }

# import os
# import shutil

# from fastapi import FastAPI, File, UploadFile
# from fastapi.responses import JSONResponse

# from database import Base, engine
# from register import register_student
# from recognize import recognize_student
# from attendance import mark_attendance

# # Create database tables
# Base.metadata.create_all(bind=engine)

# app = FastAPI(title="AI Attendance System")

# UPLOAD_FOLDER = "uploads"

# os.makedirs(UPLOAD_FOLDER, exist_ok=True)


# @app.get("/")
# def home():
#     return {
#         "message": "AI Attendance System API is Running"
#     }


# @app.post("/register")
# async def register(
#     name: str,
#     roll_no: str,
#     file: UploadFile = File(...)
# ):

#     image_path = os.path.join(
#         UPLOAD_FOLDER,
#         f"{roll_no}.jpg"
#     )

#     with open(image_path, "wb") as buffer:
#         shutil.copyfileobj(file.file, buffer)

#     register_student(
#         # name,
#         roll_no,
#         image_path
#     )

#     return JSONResponse(
#         content={
#             "message": "Student Registered Successfully"
#         }
#     )


# @app.post("/recognize")
# async def recognize(
#     file: UploadFile = File(...)
# ):

#     image_path = os.path.join(
#         UPLOAD_FOLDER,
#         "recognize.jpg"
#     )

#     with open(image_path, "wb") as buffer:
#         shutil.copyfileobj(file.file, buffer)

#     result, error = recognize_student(image_path)

#     if error:
#         return JSONResponse(
#             status_code=404,
#             content={
#                 "error": error
#             }
#         )

#     attendance = mark_attendance(
#         result["student"].id,
#         result["confidence"]
#     )

#     return JSONResponse(
#         content={
#             "name": result["student"].name,
#             "roll_no": result["student"].roll_no,
#             "confidence": round(result["confidence"], 2),
#             "attendance": attendance
#         }
#     )


import os
import shutil

from fastapi import FastAPI, File, UploadFile
from fastapi.responses import FileResponse, JSONResponse
from datetime import datetime
from fastapi import Form

from database import Base, engine
from register import register_student
from recognize import recognize_student
from attendance import mark_attendance

# Create database tables
Base.metadata.create_all(bind=engine)

app = FastAPI(title="AI Attendance System")

UPLOAD_FOLDER = "uploads"

os.makedirs(UPLOAD_FOLDER, exist_ok=True)


@app.get("/")
def home():
    if os.path.exists("index.html"):
        return FileResponse("index.html")
    return {
        "message": "AI Attendance System API is Running"
    }


from typing import List
from fastapi import UploadFile, File

@app.post("/register")
async def register(
    name: str,
    roll_no: str,
    files: List[UploadFile] = File(...)
):

    image_paths = []

    student_folder = os.path.join(
        UPLOAD_FOLDER,
        roll_no
    )

    os.makedirs(student_folder, exist_ok=True)

    for index, file in enumerate(files):

        image_path = os.path.join(
            student_folder,
            f"{index}.jpg"
        )

        with open(image_path, "wb") as buffer:
            shutil.copyfileobj(file.file, buffer)

        image_paths.append(image_path)

    try:
        register_student(
            name,
            roll_no,
            image_paths
        )
    except Exception as e:
        return JSONResponse(
            status_code=400,
            content={
                "error": str(e)
            }
        )

    return JSONResponse(
        status_code=200,
        content={
            "status_code":200,
            "message": "Student Registered Successfully"
        }
    )


# @app.post("/recognize")
# async def recognize(
#     file: UploadFile = File(...)
# ):

#     image_path = os.path.join(
#         UPLOAD_FOLDER,
#         "recognize.jpg"
#     )

#     with open(image_path, "wb") as buffer:
#         shutil.copyfileobj(file.file, buffer)

#     result, error = recognize_student(image_path)

#     if error:
#         return JSONResponse(
#             status_code=404,
#             content={
#                 "error": error
#             }
#         )

#     attendance = mark_attendance(
#         result["student"].id,
#         result["confidence"]
#     )

#     return JSONResponse(
#         content={
#             "name": result["student"].name,
#             "roll_no": result["student"].roll_no,
#             "confidence": round(result["confidence"], 2),
#             "attendance": attendance
#         }
#     )


@app.post("/recognize")
async def recognize(
    file: UploadFile = File(...),

    # session_id: str = Form(...),
    # subject_id: str = Form(...),

    # latitude: float = Form(...),
    # longitude: float = Form(...),

    # device_id: str = Form(...)
):

    image_path = os.path.join(
        UPLOAD_FOLDER,
        "recognize.jpg"
    )

    with open(image_path, "wb") as buffer:
        shutil.copyfileobj(file.file, buffer)

    # -----------------------------
    # FACE RECOGNITION
    # -----------------------------

    result, error = recognize_student(image_path)

    if error:
        return JSONResponse(
            status_code=200,
            content={
                "success": False,
                "error": error
            }
        )

    # -----------------------------
    # STUDENT INFORMATION
    # -----------------------------

    student = result["student"]

    confidence = round(
        float(result["confidence"]),
        2
    )

    # -----------------------------
    # CURRENT DATE / TIME
    # -----------------------------

    now = datetime.now()

    date = now.strftime("%Y-%m-%d")
    time = now.strftime("%H:%M:%S")

    timestamp = now.isoformat()

    # -----------------------------
    # TEMPORARY VALUES
    # -----------------------------
    #
    # These will later come from
    # session/location verification.
    #

    distance_meters = 0.0
    location_verified = True
    device_verified = True

    # -----------------------------
    # FINAL RESPONSE
    # -----------------------------

    return JSONResponse(
        content={

            "success": True,

            "message": "Attendance marked successfully",

            "faceConfidence": confidence,

            "status": "Present",

            "date": date,

            "time": time,

            "timestamp": timestamp
        }
    )

    
    # return JSONResponse(
    #     content={

    #         "success": True,

    #         "message": "Attendance marked successfully",

    #         "studentId": str(student.id),

    #         "name": student.name,

    #         "rollNumber": student.roll_no,

    #         "sessionId": session_id,

    #         "subjectId": subject_id,

    #         "faceConfidence": confidence,

    #         "latitude": latitude,

    #         "longitude": longitude,

    #         "distanceMeters": distance_meters,

    #         "locationVerified": location_verified,

    #         "deviceVerified": device_verified,

    #         "status": "Present",

    #         "date": date,

    #         "time": time,

    #         "timestamp": timestamp
    #     }
    # )