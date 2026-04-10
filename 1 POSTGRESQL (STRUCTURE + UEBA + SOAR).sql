/* =====================================================
    POSTGRESQL - SIEM + UEBA + SOAR
===================================================== */

-- TABLE LOG
CREATE TABLE IF NOT EXISTS security_risk_log (
    id SERIAL PRIMARY KEY,
    username TEXT,
    ip TEXT,
    risk_score INT,
    action TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- PROFIL UTILISATEUR
CREATE TABLE IF NOT EXISTS user_behavior_profile (
    username TEXT PRIMARY KEY,
    avg_login_hour INT,
    common_country TEXT,
    avg_risk_score FLOAT
);

-- FONCTION GEO (simplifiée)
CREATE OR REPLACE FUNCTION get_country_from_ip(ip TEXT)
RETURNS TEXT AS $$
BEGIN
    IF ip LIKE '192.%' THEN RETURN 'LOCAL';
    ELSE RETURN 'EXTERNAL';
    END IF;
END;
$$ LANGUAGE plpgsql;

-- SCORE UEBA
CREATE OR REPLACE FUNCTION calculate_ueba_score(
    p_username TEXT,
    p_ip TEXT,
    p_time TIMESTAMP,
    p_risk INT
)
RETURNS INT AS $$
DECLARE
    profile RECORD;
    score INT := 0;
BEGIN
    SELECT * INTO profile FROM user_behavior_profile WHERE username=p_username;

    IF profile IS NULL THEN RETURN 0; END IF;

    IF ABS(EXTRACT(HOUR FROM p_time) - profile.avg_login_hour) > 4 THEN
        score := score + 30;
    END IF;

    IF get_country_from_ip(p_ip) <> profile.common_country THEN
        score := score + 40;
    END IF;

    IF p_risk > profile.avg_risk_score * 1.5 THEN
        score := score + 30;
    END IF;

    RETURN score;
END;
$$ LANGUAGE plpgsql;

-- BLOCAGE IP
CREATE OR REPLACE FUNCTION block_ip(ip TEXT)
RETURNS VOID AS $$
BEGIN
    EXECUTE format('COPY (SELECT 1) TO PROGRAM ''iptables -A INPUT -s %s -j DROP'';', ip);
END;
$$ LANGUAGE plpgsql;

-- MOTEUR UEBA
CREATE OR REPLACE FUNCTION ueba_engine()
RETURNS TRIGGER AS $$
DECLARE
    score INT;
BEGIN
    score := calculate_ueba_score(NEW.username, NEW.ip, NEW.created_at, NEW.risk_score);

    IF score >= 50 THEN
        PERFORM pg_notify('alert_channel', json_build_object(
            'user', NEW.username,
            'ip', NEW.ip,
            'score', score
        )::text);
    END IF;

    IF score >= 80 THEN
        PERFORM block_ip(NEW.ip);
    END IF;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- TRIGGER
DROP TRIGGER IF EXISTS ueba_trigger ON security_risk_log;

CREATE TRIGGER ueba_trigger
AFTER INSERT ON security_risk_log
FOR EACH ROW EXECUTE FUNCTION ueba_engine();
