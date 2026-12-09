from flask import Flask

app = Flask(__name__)


@app.route("/")
def home():
    return "Same app. Hardened base. Nothing in the code changed.\n"


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8080)
