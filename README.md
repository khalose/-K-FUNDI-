# K-FUNDI: Network-Resilient Mobile Marketplace for Informal Artisan Discovery

**Course:** APT 4900A — Final-Term Project (United States International University – Africa)  
**Student:** Abdikhalid Ibrahim (ID: 670864)  
**Supervisor:** Prof. Stanley Githinji  

## Overview
K-FUNDI is a cross-platform mobile application built with **Flutter (Dart)** and **Google Firebase** that connects urban households in Nairobi with verified informal tradespeople (*Fundis*). Designed under a Design Science Research (DSR) framework, the system addresses unverified word-of-mouth hiring, lack of proximity discovery, and mobile app crashes caused by unstable 3G/4G mobile connections.

---

## System Architecture & Database Used
* **Frontend Framework:** Flutter SDK (Dart v3.x) featuring a high-contrast outdoor dark UI (`#0E1110`).
* **Backend & Authentication:** Google Firebase (`firebase_auth` supporting Kenyan `+254` phone OTP and Email/Password).
* **Database:** **Cloud Firestore (NoSQL Document Database)** with offline persistence enabled and role-based Firestore Security Rules.
  * `users` collection: Stores user profiles (`uid`, `name`, `phoneNumber`, `role` [`client` | `fundi` | `admin`], `isApproved`, and trade `metadata`).
  * `chats` collection & `messages` sub-collection: Stores real-time client-artisan negotiation threads.
* **Geolocation Engine:** Flutter `geolocator` package for client GPS coordinate retrieval and proximity distance scoring.

---

## How to Run the Application & Backend

### Prerequisites
* Flutter SDK (`3.x` or higher) & Dart SDK
* Android Studio / VS Code with Android Emulator (API 29+) or physical Android device
* Active Firebase project configured with `google-services.json` (excluded from public repo for security)

### Setup Instructions
1. **Clone the repository:**
   ```bash
   git clone [https://github.com/](https://github.com/)<khalose>/-K-FUNDI-.git
   cd -K-FUNDI-
