import os
from datetime import datetime, date
from functools import wraps
from flask import Flask, render_template, request, redirect, url_for, session, flash
import mysql.connector
from mysql.connector import Error
from werkzeug.security import generate_password_hash, check_password_hash
from dotenv import load_dotenv

load_dotenv()
app = Flask(__name__)
app.secret_key = os.getenv("FLASK_SECRET_KEY", "dev-key-change-me")

def db():
    return mysql.connector.connect(
        host=os.getenv("MYSQL_HOST", "localhost"),
        user=os.getenv("MYSQL_USER", "root"),
        password=os.getenv("MYSQL_PASSWORD", "Password"),
        database=os.getenv("MYSQL_DATABASE", "coworking_db"),
    )

def query(sql, params=(), fetch="all", commit=False):
    conn = db()
    cur = conn.cursor(dictionary=True)
    try:
        cur.execute(sql, params)
        result = cur.fetchall() if fetch == "all" else (cur.fetchone() if fetch == "one" else None)
        if commit:
            conn.commit()
        return result
    finally:
        cur.close()
        conn.close()

def execute(sql, params=()):
    conn = db()
    cur = conn.cursor()
    try:
        cur.execute(sql, params)
        conn.commit()
        return cur.lastrowid
    finally:
        cur.close()
        conn.close()

def login_required(f):
    @wraps(f)
    def wrapped(*args, **kwargs):
        if not session.get("user_id"):
            flash("Please log in to continue.", "warning")
            return redirect(url_for("login"))
        return f(*args, **kwargs)
    return wrapped

def admin_required(f):
    @wraps(f)
    def wrapped(*args, **kwargs):
        if session.get("role") != "admin":
            flash("Admin access required.", "danger")
            return redirect(url_for("index"))
        return f(*args, **kwargs)
    return wrapped

@app.route("/")
def index():
    rooms = query("""SELECT r.*, l.location_name, l.city
        FROM rooms r JOIN locations l ON l.location_id=r.location_id
        WHERE r.status='Available' ORDER BY r.room_id LIMIT 6""")
    return render_template("index.html", rooms=rooms)

@app.route("/register", methods=["GET","POST"])
def register():
    if request.method == "POST":
        name=request.form.get("name","").strip()
        email=request.form.get("email","").strip().lower()
        phone=request.form.get("phone","").strip()
        password=request.form.get("password","")
        if not name or not email or len(password)<6:
            flash("Enter your name, valid email and password (minimum 6 characters).", "danger")
            return render_template("register.html")
        try:
            execute("INSERT INTO users(name,email,phone,password_hash) VALUES(%s,%s,%s,%s)",
                    (name,email,phone,generate_password_hash(password)))
            flash("Account created. Please log in.", "success")
            return redirect(url_for("login"))
        except Error as e:
            if getattr(e, "errno", None) == 1062:
                flash("That email is already registered.", "danger")
            else:
                flash(f"Could not register: {e}", "danger")
    return render_template("register.html")

@app.route("/login", methods=["GET","POST"])
def login():
    if request.method == "POST":
        email=request.form.get("email","").strip().lower()
        password=request.form.get("password","")
        user=query("SELECT * FROM users WHERE email=%s",(email,),fetch="one")
        if user and check_password_hash(user["password_hash"],password):
            session.clear()
            session["user_id"]=user["user_id"]
            session["name"]=user["name"]
            session["role"]=user["role"]
            flash("Welcome back!", "success")
            return redirect(url_for("admin" if user["role"]=="admin" else "dashboard"))
        flash("Incorrect email or password.", "danger")
    return render_template("login.html")

@app.route("/logout")
def logout():
    session.clear()
    flash("You have logged out.", "info")
    return redirect(url_for("index"))

@app.route("/rooms")
def rooms():
    city=request.args.get("city","").strip()
    room_type=request.args.get("type","").strip()
    sql="""SELECT r.*,l.location_name,l.city,
        GROUP_CONCAT(a.amenity_name SEPARATOR ', ') AS amenities
        FROM rooms r JOIN locations l ON l.location_id=r.location_id
        LEFT JOIN room_amenities ra ON ra.room_id=r.room_id
        LEFT JOIN amenities a ON a.amenity_id=ra.amenity_id
        WHERE r.status='Available'"""
    params=[]
    if city:
        sql+=" AND l.city LIKE %s"; params.append(f"%{city}%")
    if room_type:
        sql+=" AND r.room_type=%s"; params.append(room_type)
    sql+=" GROUP BY r.room_id ORDER BY r.price_per_hour"
    return render_template("rooms.html", rooms=query(sql,params), city=city, room_type=room_type)

@app.route("/dashboard")
@login_required
def dashboard():
    my_bookings=query("""SELECT b.*,r.room_name,r.room_type,l.location_name,l.city
        FROM bookings b JOIN rooms r ON r.room_id=b.room_id
        JOIN locations l ON l.location_id=r.location_id
        WHERE b.user_id=%s ORDER BY b.booking_date DESC,b.start_time DESC LIMIT 5""",
        (session["user_id"],))
    return render_template("dashboard.html", bookings=my_bookings)

@app.route("/book/<int:room_id>", methods=["GET","POST"])
@login_required
def book(room_id):
    room=query("""SELECT r.*,l.location_name,l.city FROM rooms r JOIN locations l
        ON l.location_id=r.location_id WHERE r.room_id=%s""",(room_id,),fetch="one")
    if not room or room["status"]!="Available":
        flash("This room is not available for booking.", "danger")
        return redirect(url_for("rooms"))
    if request.method=="POST":
        try:
            booking_date=request.form["booking_date"]
            start=request.form["start_time"]
            end=request.form["end_time"]
            start_dt=datetime.strptime(start,"%H:%M")
            end_dt=datetime.strptime(end,"%H:%M")
            if date.fromisoformat(booking_date)<date.today() or end_dt<=start_dt:
                raise ValueError("Choose a valid future date and end time after start time.")
            overlap=query("""SELECT booking_id FROM bookings
                WHERE room_id=%s AND booking_date=%s AND booking_status IN ('Pending','Confirmed')
                AND start_time < %s AND end_time > %s LIMIT 1""",
                (room_id,booking_date,end,start),fetch="one")
            if overlap:
                flash("That room is already booked during this time. Try another slot.", "danger")
                return render_template("book.html",room=room)
            hours=(end_dt-start_dt).seconds/3600
            amount=float(room["price_per_hour"])*hours
            conn=db()
            cur=conn.cursor()
            try:
                cur.execute("""INSERT INTO bookings(user_id,room_id,booking_date,start_time,end_time,total_amount,booking_status)
                    VALUES(%s,%s,%s,%s,%s,%s,'Confirmed')""",
                    (session["user_id"],room_id,booking_date,start,end,amount))
                bid=cur.lastrowid
                cur.execute("""INSERT INTO payments(booking_id,amount,payment_method,payment_status)
                    VALUES(%s,%s,%s,'Paid')""",(bid,amount,request.form.get("payment_method","UPI")))
                conn.commit()
            finally:
                cur.close(); conn.close()
            flash(f"Booking confirmed! Booking #{bid}. Demo payment recorded.", "success")
            return redirect(url_for("my_bookings"))
        except ValueError as e:
            flash(str(e), "danger")
        except Error as e:
            flash(f"Database error: {e}", "danger")
    return render_template("book.html",room=room)

@app.route("/my-bookings")
@login_required
def my_bookings():
    rows=query("""SELECT b.*,r.room_name,r.room_type,l.location_name,l.city,
        p.payment_status,p.payment_method
        FROM bookings b JOIN rooms r ON r.room_id=b.room_id
        JOIN locations l ON l.location_id=r.location_id
        LEFT JOIN payments p ON p.booking_id=b.booking_id
        WHERE b.user_id=%s ORDER BY b.booking_date DESC,b.start_time DESC""",(session["user_id"],))
    return render_template("my_bookings.html", bookings=rows)

@app.route("/cancel/<int:booking_id>", methods=["POST"])
@login_required
def cancel(booking_id):
    b=query("SELECT * FROM bookings WHERE booking_id=%s AND user_id=%s",
            (booking_id,session["user_id"]),fetch="one")
    if not b:
        flash("Booking not found.", "danger")
    elif b["booking_status"] in ("Cancelled","Completed"):
        flash("This booking cannot be cancelled.", "warning")
    else:
        execute("UPDATE bookings SET booking_status='Cancelled' WHERE booking_id=%s",(booking_id,))
        execute("UPDATE payments SET payment_status='Refunded' WHERE booking_id=%s",(booking_id,))
        flash("Booking cancelled. Demo payment marked refunded.", "success")
    return redirect(url_for("my_bookings"))

@app.route("/admin")
@login_required
@admin_required
def admin():
    stats=query("""SELECT
        (SELECT COUNT(*) FROM users WHERE role='customer') AS customers,
        (SELECT COUNT(*) FROM rooms) AS rooms,
        (SELECT COUNT(*) FROM bookings) AS bookings,
        (SELECT COALESCE(SUM(amount),0) FROM payments WHERE payment_status='Paid') AS revenue""",fetch="one")
    bookings=query("""SELECT b.*,u.name AS customer,r.room_name,l.location_name,
        p.payment_status FROM bookings b JOIN users u ON u.user_id=b.user_id
        JOIN rooms r ON r.room_id=b.room_id JOIN locations l ON l.location_id=r.location_id
        LEFT JOIN payments p ON p.booking_id=b.booking_id
        ORDER BY b.created_at DESC LIMIT 30""")
    locations=query("SELECT * FROM locations ORDER BY location_name")
    return render_template("admin.html",stats=stats,bookings=bookings,locations=locations)

@app.route("/admin/rooms/add",methods=["POST"])
@login_required
@admin_required
def add_room():
    try:
        execute("""INSERT INTO rooms(location_id,room_name,room_type,capacity,price_per_hour,description)
            VALUES(%s,%s,%s,%s,%s,%s)""",
            (request.form["location_id"],request.form["room_name"],request.form["room_type"],
             request.form["capacity"],request.form["price"],request.form.get("description","")))
        flash("Room added.", "success")
    except Error as e:
        flash(f"Could not add room: {e}", "danger")
    return redirect(url_for("admin"))

@app.route("/admin/bookings/<int:booking_id>/status",methods=["POST"])
@login_required
@admin_required
def admin_booking_status(booking_id):
    status=request.form.get("status")
    if status in ("Confirmed","Cancelled","Completed","Pending"):
        execute("UPDATE bookings SET booking_status=%s WHERE booking_id=%s",(status,booking_id))
        if status=="Cancelled":
            execute("UPDATE payments SET payment_status='Refunded' WHERE booking_id=%s",(booking_id,))
        flash("Booking status updated.", "success")
    return redirect(url_for("admin"))

@app.errorhandler(500)
def server_error(e):
    return render_template("error.html",message="Internal server error. Check the terminal for details."),500

if __name__=="__main__":
    app.run(debug=True)
