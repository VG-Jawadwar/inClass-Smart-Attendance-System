from sqlalchemy import Column
from sqlalchemy import Integer
from sqlalchemy import String
from sqlalchemy import Float
from database import Base


class Student(Base):

    __tablename__ = "students"

    id = Column(Integer, primary_key=True)

    name = Column(String)

    roll_no = Column(String, unique=True)

    embedding_file = Column(String)


class Attendance(Base):

    __tablename__ = "attendance"

    id = Column(Integer, primary_key=True)

    student_id = Column(Integer)

    date = Column(String)

    time = Column(String)

    confidence = Column(Float)

    status = Column(String)